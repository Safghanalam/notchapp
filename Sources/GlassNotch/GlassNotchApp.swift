import GlassNotchCore
import SwiftUI

@main
struct GlassNotchApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("GlassNotch", systemImage: "rectangle.topthird.inset.filled") {
            Button(appDelegate.viewModel.isExpanded ? "Collapse Notch" : "Expand Notch") {
                appDelegate.viewModel.toggleExpanded()
            }

            Divider()

            ForEach(NotchTab.allCases) { tab in
                Button {
                    appDelegate.viewModel.expand(to: tab)
                } label: {
                    Label(tab.title, systemImage: tab.symbolName)
                }
            }

            Divider()

            Button(appDelegate.viewModel.isPinned ? "Unpin Notch" : "Pin Notch Open") {
                appDelegate.viewModel.togglePin()
            }

            Button("Settings...") {
                appDelegate.showSettingsWindow()
            }
            .keyboardShortcut(",", modifiers: .command)

            Toggle(
                "Launch at Login",
                isOn: Binding(
                    get: { appDelegate.viewModel.launchAtLogin.isEnabled },
                    set: { appDelegate.viewModel.launchAtLogin.setEnabled($0) }
                )
            )

            Divider()

            Button("Quit GlassNotch") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: .command)
        }
    }
}
