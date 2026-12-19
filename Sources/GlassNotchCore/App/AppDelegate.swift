import AppKit
import SwiftUI

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    public let viewModel = NotchViewModel()
    private var windowController: NotchWindowController?
    private var settingsWindow: NSWindow?

    public override init() {
        super.init()
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        viewModel.onOpenSettings = { [weak self] in
            self?.showSettingsWindow()
        }

        windowController = NotchWindowController(viewModel: viewModel)
        viewModel.startServices()
    }

    public func applicationWillTerminate(_ notification: Notification) {
        viewModel.stopServices()
    }

    public func showSettingsWindow() {
        if let settingsWindow {
            settingsWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let contentView = SettingsView(viewModel: viewModel) { [weak self] in
            self?.windowController?.updateScreenPlacement()
        }
        let hosting = NSHostingController(rootView: contentView)
        let window = NSWindow(contentViewController: hosting)
        window.title = "GlassNotch Settings"
        window.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 480, height: 470))
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.settingsWindow = window
    }

    public func refreshPlacement() {
        windowController?.updateScreenPlacement()
    }
}
