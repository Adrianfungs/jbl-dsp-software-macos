import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        if let icon = ResourceLoader.image(named: "jbl_logo") {
            // Keep Info.plist CFBundleIconFile as primary icon; dock badge fallback if needed
            _ = icon
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct JBLDSPSoftwareApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup("JBL DSP Software (macOS)") {
            ContentView()
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1260, height: 820)
    }
}
