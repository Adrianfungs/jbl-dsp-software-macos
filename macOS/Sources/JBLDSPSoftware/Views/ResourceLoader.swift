import AppKit
import SwiftUI

enum ResourceLoader {
    private static let cacheLock = NSLock()
    private static var imageCache: [String: NSImage] = [:]

    static func image(named name: String) -> NSImage? {
        cacheLock.lock()
        if let cached = imageCache[name] {
            cacheLock.unlock()
            return cached
        }
        cacheLock.unlock()

        let url = Bundle.main.url(forResource: name, withExtension: "png")
            ?? Bundle.module.url(forResource: name, withExtension: "png")
        guard let url, let img = NSImage(contentsOf: url) else {
            return nil
        }

        cacheLock.lock()
        imageCache[name] = img
        cacheLock.unlock()
        return img
    }

    @ViewBuilder
    static func swiftUIImage(named name: String) -> some View {
        if let nsImg = image(named: name) {
            Image(nsImage: nsImg)
                .resizable()
                .interpolation(.high)
        } else {
            EmptyView()
        }
    }
}
