import SwiftUI
import AppKit

@main
enum Main {
    @MainActor static func main() {
        let a = CommandLine.arguments
        if let i = a.firstIndex(of: "--render"), a.count > i + 1 {
            do { try Render.run(a[i + 1], a.count > i + 2 ? a[i + 2] : "phrase") } catch { print("render failed: \(error)"); exit(1) }
            return
        }
        if let i = a.firstIndex(of: "--shot"), a.count > i + 1 {
            exit(Shot.run(a[i + 1], a.count > i + 2 ? a[i + 2] : "playing") ? 0 : 1)
        }
        LidcordionApp.main()
    }
}

struct LidcordionApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var model = LidModel()
    private let motion = Motion()

    var body: some Scene {
        WindowGroup("Lidcordion") {
            Instrument(m: model, motion: motion)
                .frame(minWidth: 960, minHeight: 600)
                .onAppear {
                    model.boot()
                    goFull(8)
                }
        }
        .windowStyle(.hiddenTitleBar)
    }

    // straight into fullscreen. macOS ignores this while the app's still coming to the front, so keep asking until it sticks
    private func goFull(_ tries: Int) {
        guard tries > 0 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + (tries == 8 ? 0.2 : 1)) {
            if let w = NSApp.windows.first(where: { $0.canBecomeMain }) {
                if w.styleMask.contains(.fullScreen) { return }
                w.collectionBehavior.insert(.fullScreenPrimary)
                if NSApp.isActive { w.toggleFullScreen(nil) } else { NSApp.activate(ignoringOtherApps: true) }
            }
            goFull(tries - 1)
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ n: Notification) {
        // needed when launched from terminal so we get a dock icon + keyboard focus
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }
}
