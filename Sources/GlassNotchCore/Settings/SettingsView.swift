import AppKit
import SwiftUI

public struct SettingsView: View {
    @Bindable var viewModel: NotchViewModel
    let onPlacementChanged: () -> Void

    public init(viewModel: NotchViewModel, onPlacementChanged: @escaping () -> Void) {
        self.viewModel = viewModel
        self.onPlacementChanged = onPlacementChanged
    }

    public var body: some View {
        Form {
            Section("General") {
                Toggle(
                    "Launch at Login",
                    isOn: Binding(
                        get: { viewModel.launchAtLogin.isEnabled },
                        set: { viewModel.launchAtLogin.setEnabled($0) }
                    )
                )

                Toggle("Expand on Hover", isOn: Binding(
                    get: { viewModel.settings.expandOnHover },
                    set: { viewModel.settings.expandOnHover = $0 }
                ))

                if viewModel.settings.expandOnHover {
                    HStack {
                        Text("Hover open delay")
                        Spacer()
                        Text(String(format: "%.2fs", viewModel.settings.hoverOpenDelay))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    Slider(
                        value: Binding(
                            get: { viewModel.settings.hoverOpenDelay },
                            set: { viewModel.settings.hoverOpenDelay = $0 }
                        ),
                        in: 0.05...0.60,
                        step: 0.05
                    )

                    HStack {
                        Text("Hover close delay")
                        Spacer()
                        Text(String(format: "%.2fs", viewModel.settings.hoverCloseDelay))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    Slider(
                        value: Binding(
                            get: { viewModel.settings.hoverCloseDelay },
                            set: { viewModel.settings.hoverCloseDelay = $0 }
                        ),
                        in: 0.10...0.80,
                        step: 0.05
                    )
                }

                Toggle("Show pill on external / non-notch displays", isOn: Binding(
                    get: { viewModel.settings.showOnExternalDisplays },
                    set: {
                        viewModel.settings.showOnExternalDisplays = $0
                        onPlacementChanged()
                    }
                ))

                Toggle("Hide during fullscreen apps", isOn: Binding(
                    get: { viewModel.settings.hideInFullscreen },
                    set: {
                        viewModel.settings.hideInFullscreen = $0
                        onPlacementChanged()
                    }
                ))
            }

            Section("Media Sources") {
                ForEach(MediaSource.allCases) { source in
                    HStack {
                        Toggle(
                            source.displayName,
                            isOn: Binding(
                                get: { viewModel.settings.isMediaSourceEnabled(source) },
                                set: { enabled in
                                    viewModel.settings.setMediaSource(source, enabled: enabled)
                                    Task { await viewModel.media.refresh() }
                                }
                            )
                        )
                        if viewModel.media.permissionWarnings[source] != nil {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                                .help("Automation permission denied — check System Settings → Privacy & Security → Automation.")
                        }
                    }
                }

                Button("Open Automation Privacy Settings") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .font(.caption)
            }

            Section("Calendars") {
                if viewModel.calendar.hasAccess {
                    if viewModel.calendar.availableCalendars.isEmpty {
                        Text("No calendars found.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(viewModel.calendar.availableCalendars) { cal in
                            Toggle(
                                isOn: Binding(
                                    get: {
                                        viewModel.settings.selectedCalendarIDs.isEmpty ||
                                        viewModel.settings.selectedCalendarIDs.contains(cal.id)
                                    },
                                    set: { isOn in
                                        if viewModel.settings.selectedCalendarIDs.isEmpty {
                                            viewModel.settings.selectedCalendarIDs = Set(viewModel.calendar.availableCalendars.map(\.id))
                                        }
                                        if isOn {
                                            viewModel.settings.selectedCalendarIDs.insert(cal.id)
                                        } else {
                                            viewModel.settings.selectedCalendarIDs.remove(cal.id)
                                        }
                                        viewModel.calendar.reloadAll()
                                    }
                                )
                            ) {
                                HStack(spacing: 6) {
                                    Circle()
                                        .fill(cal.color)
                                        .frame(width: 8, height: 8)
                                    Text(cal.title)
                                    Text("· \(cal.sourceName)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                } else {
                    HStack {
                        Text(viewModel.calendar.isDenied ? "Calendar access denied." : "Calendar access not granted yet.")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button(viewModel.calendar.isDenied ? "Open Settings" : "Allow") {
                            if viewModel.calendar.isDenied {
                                viewModel.calendar.openSystemSettings()
                            } else {
                                viewModel.calendar.requestAccess()
                            }
                        }
                    }
                }
            }

            if let err = viewModel.launchAtLogin.lastError {
                Section {
                    Text(err)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 470)
    }
}
