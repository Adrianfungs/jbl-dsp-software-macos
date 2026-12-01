import Foundation
import Darwin

struct SerialPortInfo: Identifiable, Hashable {
    let path: String
    let name: String
    var isLikelyCH340: Bool {
        let lower = name.lowercased()
        return lower.contains("usbserial") || lower.contains("wch") || lower.contains("ch34") || lower.contains("usbmodem")
    }
    var id: String { path }
}

final class SerialPortManager {
    private var fd: Int32 = -1
    private var readSource: DispatchSourceRead?
    private var closeGroup: DispatchGroup?
    private let ioQueue = DispatchQueue(label: "com.jbl.dsp.serial.io", qos: .userInitiated)
    private let ioQueueKey = DispatchSpecificKey<Bool>()
    private let stateLock = NSLock()
    private let parser = DSPFrameParser()

    var onFramesReceived: (([DSPFrame]) -> Void)?
    var onRawLog: ((String) -> Void)?
    var onDisconnect: ((String) -> Void)?
    var verboseRxLogging: Bool = false

    private var _isOpen: Bool = false
    private var _currentPortPath: String?

    var currentPortPath: String? {
        stateLock.lock()
        defer { stateLock.unlock() }
        return _currentPortPath
    }

    var isOpen: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return _isOpen
    }

    private static let iossIoSpeedRequest: UInt = {
        // _IOW('T', 2, speed_t) — IOSSIOSPEED from <IOKit/serial/ioss.h>
        let iocIn: UInt = 0x80000000
        let size = UInt(MemoryLayout<speed_t>.size)
        return iocIn | (size << 16) | (UInt(0x54) << 8) | 2
    }()

    init() {
        ioQueue.setSpecific(key: ioQueueKey, value: true)
    }

    static func listAvailablePorts() -> [SerialPortInfo] {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(atPath: "/dev") else { return [] }
        let excludedPrefixes = ["cu.Bluetooth", "cu.debug-console", "cu.wlan-debug"]
        return entries
            .filter { name in
                guard name.hasPrefix("cu.") else { return false }
                return !excludedPrefixes.contains(where: { name.hasPrefix($0) })
            }
            .sorted { a, b in
                let rank: (String) -> Int = { name in
                    let l = name.lowercased()
                    if l.contains("wchusbserial") || l.contains("ch34") { return 0 }
                    if l.contains("usbserial") { return 1 }
                    if l.contains("usbmodem") || l.contains("usb") { return 2 }
                    return 3
                }
                let ra = rank(a)
                let rb = rank(b)
                if ra != rb { return ra < rb }
                return a < b
            }
            .map { SerialPortInfo(path: "/dev/\($0)", name: $0) }
    }

    func openPort(path: String, baudRate: speed_t = speed_t(B115200)) throws {
        // Ensure any previous fd is completely closed before opening the device again (critical with TIOCEXCL + DriverKit).
        closePort(waitForCleanup: true)

        let descriptor = Darwin.open(path, O_RDWR | O_NOCTTY | O_NONBLOCK)
        guard descriptor >= 0 else {
            let errCode = errno
            let err = String(cString: strerror(errCode))
            let hint = errCode == EBUSY ? " (port is busy — close other serial monitors or stale sessions)" : ""
            throw NSError(domain: "SerialPortManager", code: Int(errCode), userInfo: [
                NSLocalizedDescriptionKey: "Failed to open \(path): \(err)\(hint)"
            ])
        }

        // Prevent concurrent opens from other processes while active.
        if Darwin.ioctl(descriptor, TIOCEXCL) != 0 {
            onRawLog?("Warning: TIOCEXCL unavailable on \(path): \(String(cString: strerror(errno)))")
        }

        var options = termios()
        if tcgetattr(descriptor, &options) != 0 {
            let errCode = errno
            let err = String(cString: strerror(errCode))
            Darwin.close(descriptor)
            throw NSError(domain: "SerialPortManager", code: Int(errCode), userInfo: [
                NSLocalizedDescriptionKey: "tcgetattr failed on \(path): \(err)"
            ])
        }

        cfmakeraw(&options)
        cfsetispeed(&options, baudRate)
        cfsetospeed(&options, baudRate)

        options.c_cflag &= ~tcflag_t(PARENB | CSTOPB | CSIZE | CRTSCTS | HUPCL)
        options.c_cflag |= tcflag_t(CS8 | CREAD | CLOCAL)
        options.c_iflag &= ~tcflag_t(IGNBRK | BRKINT | PARMRK | ISTRIP | INLCR | IGNCR | ICRNL | IXON | IXOFF | IXANY)
        options.c_lflag &= ~tcflag_t(ICANON | ECHO | ECHOE | ECHONL | ISIG | IEXTEN)
        options.c_oflag &= ~tcflag_t(OPOST)

        // Non-blocking read via DispatchSource (<sys/termios.h>: VMIN = 1, VTIME = 0)
        // Crucial on Darwin: VMIN=0 makes read() return 0 (indistinguishable from EOF) on empty buffer;
        // VMIN=1 with O_NONBLOCK returns -1 (EAGAIN) when empty and 0 only on real hangup/disconnect.
        options.c_cc.16 = 1
        options.c_cc.17 = 0

        if tcsetattr(descriptor, TCSANOW, &options) != 0 {
            let errCode = errno
            let err = String(cString: strerror(errCode))
            Darwin.close(descriptor)
            throw NSError(domain: "SerialPortManager", code: Int(errCode), userInfo: [
                NSLocalizedDescriptionKey: "tcsetattr failed on \(path): \(err)"
            ])
        }

        // DriverKit IOUserSerial / AppleUSBCHCOM requires IOSSIOSPEED after tcsetattr to lock exact baud rate.
        var speed = baudRate
        if Darwin.ioctl(descriptor, Self.iossIoSpeedRequest, &speed) != 0 {
            onRawLog?("Note: IOSSIOSPEED \(baudRate) returned \(String(cString: strerror(errno))) on \(path); using termios baud.")
        }

        // Assert DTR & RTS so CH340 USB-to-Serial wakes up MCU UART interface reliably.
        var modemBits = Int32(TIOCM_DTR | TIOCM_RTS)
        if Darwin.ioctl(descriptor, TIOCMBIS, &modemBits) != 0 {
            onRawLog?("Note: TIOCMBIS DTR/RTS returned \(String(cString: strerror(errno))) on \(path)")
        }

        tcflush(descriptor, TCIOFLUSH)

        let group = DispatchGroup()
        group.enter()

        let source = DispatchSource.makeReadSource(fileDescriptor: descriptor, queue: ioQueue)
        source.setEventHandler { [weak self] in
            self?.handleReadEvent()
        }
        source.setCancelHandler { [descriptor, group] in
            Darwin.close(descriptor)
            group.leave()
        }

        ioQueue.sync {
            self.fd = descriptor
            self.readSource = source
            self.closeGroup = group
            self.parser.reset()
        }

        stateLock.lock()
        self._isOpen = true
        self._currentPortPath = path
        stateLock.unlock()

        source.resume()
        onRawLog?("Opened \(path) at \(baudRate) 8N1 (raw + TIOCEXCL + DTR/RTS)")
    }

    func closePort(waitForCleanup: Bool = false) {
        let group: DispatchGroup?
        if DispatchQueue.getSpecific(key: ioQueueKey) == true {
            group = closePortOnIOQueue()
        } else {
            group = ioQueue.sync {
                closePortOnIOQueue()
            }
        }
        if waitForCleanup, let group, DispatchQueue.getSpecific(key: ioQueueKey) != true {
            _ = group.wait(timeout: .now() + .seconds(1))
        }
    }

    private func closePortOnIOQueue() -> DispatchGroup? {
        let source = readSource
        let currentFd = fd
        let group = closeGroup
        readSource = nil
        closeGroup = nil
        fd = -1
        parser.reset()

        stateLock.lock()
        _isOpen = false
        _currentPortPath = nil
        stateLock.unlock()

        if let source {
            source.cancel()
            return group
        } else if currentFd >= 0 {
            Darwin.close(currentFd)
        }
        return nil
    }

    func send(_ bytes: [UInt8], logLabel: String? = nil) {
        ioQueue.async { [weak self] in
            guard let self, self.fd >= 0 else { return }
            let hex = bytes.map { String(format: "%02X", $0) }.joined(separator: " ")
            if let logLabel {
                self.onRawLog?("TX [\(logLabel)]: \(hex)")
            } else {
                self.onRawLog?("TX: \(hex)")
            }

            var writeFailed: String?
            bytes.withUnsafeBytes { rawBuf in
                guard let base = rawBuf.baseAddress else { return }
                var totalWritten = 0
                var retries = 0
                while totalWritten < bytes.count {
                    let written = Darwin.write(self.fd, base.advanced(by: totalWritten), bytes.count - totalWritten)
                    if written > 0 {
                        totalWritten += written
                        retries = 0
                    } else if errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR {
                        retries += 1
                        if retries > 250 {
                            writeFailed = "Serial write timed out (EAGAIN)"
                            break
                        }
                        usleep(1000)
                    } else {
                        writeFailed = "Serial write error: \(String(cString: strerror(errno)))"
                        break
                    }
                }
            }

            if let writeFailed {
                self.onRawLog?(writeFailed)
                _ = self.closePortOnIOQueue()
                self.onDisconnect?(writeFailed)
            }
        }
    }

    private func handleReadEvent() {
        guard fd >= 0 else { return }
        var chunkBuffer = [UInt8]()
        var scratch = [UInt8](repeating: 0, count: 4096)
        var disconnectMessage: String?

        while fd >= 0 {
            let n = Darwin.read(fd, &scratch, scratch.count)
            if n > 0 {
                chunkBuffer.append(contentsOf: scratch[0..<n])
                if chunkBuffer.count >= 32768 {
                    break
                }
            } else if n == 0 {
                let port = currentPortPath ?? "serial port"
                disconnectMessage = "\(port) disconnected (EOF)"
                break
            } else {
                let errCode = errno
                if errCode == EAGAIN || errCode == EWOULDBLOCK {
                    break
                } else if errCode == EINTR {
                    continue
                } else {
                    disconnectMessage = "Serial read error: \(String(cString: strerror(errCode)))"
                    break
                }
            }
        }

        if !chunkBuffer.isEmpty {
            if verboseRxLogging {
                let hex = chunkBuffer.prefix(32).map { String(format: "%02X", $0) }.joined(separator: " ")
                onRawLog?("RX (\(chunkBuffer.count)B): \(hex)\(chunkBuffer.count > 32 ? " ..." : "")")
            }
            let frames = parser.feed(chunkBuffer)
            if !frames.isEmpty {
                onFramesReceived?(frames)
            }
        }

        if let disconnectMessage {
            _ = closePortOnIOQueue()
            onDisconnect?(disconnectMessage)
        }
    }

    deinit {
        closePort(waitForCleanup: false)
    }
}
