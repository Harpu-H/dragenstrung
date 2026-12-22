import SwiftUI

/// Compact menu for the menu bar icon. "All controls" reaches the full panel.
struct DragonMenuView: View {
    @ObservedObject private var keepAwake = KeepAwakeManager.shared
    @ObservedObject private var mic = MicMuteService.shared
    @AppStorage(DefaultsKey.dragonLyricsPillEnabled) private var lyricsPill = false
    @State private var showAll = false
    /// Dragenstrung: inside the notch the full panel needs the island's size.
    var notchSize: CGSize? = nil

    private let ember = Color(red: 1, green: 0.54, blue: 0)
    private let surface = Color(red: 0x11 / 255, green: 0x13 / 255, blue: 0x16 / 255)

    var body: some View {
        Group {
            if showAll {
                VStack(spacing: 0) {
                    Button { showAll = false } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left").font(.system(size: 10, weight: .semibold))
                            Text("Back").font(.system(size: 11))
                            Spacer()
                        }
                        .foregroundStyle(.white.opacity(0.55))
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    MenuPanelView(notchSize: notchSize)
                }
            } else {
                menu
            }
        }
        .tint(ember)
    }

    private var menu: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 7) {
                DragonSlitEye(width: 16)
                Text(AppInfo.name).font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .padding(.bottom, 10)

            divider
            toggleRow("Keep awake", isOn: Binding(get: { keepAwake.isActive },
                                                  set: { on in if on != keepAwake.isActive { keepAwake.toggle() } }))
            divider
            toggleRow("Mute microphone", isOn: Binding(get: { mic.isMuted },
                                                       set: { mic.setMuted($0) }))
            divider
            toggleRow("Lyrics pill", isOn: Binding(get: { lyricsPill }, set: { on in
                // The pill's lyrics need the island's lyrics feature on too.
                if on { UserDefaults.standard.set(true, forKey: DefaultsKey.notchLyricsEnabled) }
                lyricsPill = on
            }))
            divider
            actionRow("Clipboard", hint: hint(.clipboard)) {
                ClipboardHistoryService.shared.showHistoryWindow(preferNotch: false)
            }
            divider
            actionRow("Screenshot", hint: hint(.screenshot)) {
                ScreenshotService.shared.capture()
            }
            divider
            actionRow("All controls…", hint: nil) { showAll = true }
            divider

            HStack {
                plain("Settings…") {
                    SettingsRouter.shared.page = PanelInteractionState.shared.hostedSettingsPage ?? .general
                    appDelegate()?.openSettingsWindow()
                }
                Spacer()
                plain("Quit") { NSApp.terminate(nil) }
            }
            .padding(.top, 10)
        }
        .padding(13)
        .frame(width: 260)
        .background(surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.5))
        .environment(\.colorScheme, .dark)
    }

    private var divider: some View {
        Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5)
    }

    private func hint(_ role: GlobalShortcutRole) -> String? {
        guard role.isAvailable(using: { $0.isAvailable }),
              role.requiredEnableKeys.allSatisfy({ UserDefaults.standard.bool(forKey: $0) })
        else { return nil }
        return role.assignedShortcut()?.displayString
    }

    private func toggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        // Dragenstrung: label left, switch on the right edge, as a native menu.
        HStack {
            Text(title).font(.system(size: 12)).foregroundStyle(.white)
            Spacer(minLength: 12)
            Toggle(title, isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
                .tint(ember)
        }
        .padding(.vertical, 7)
    }

    private func actionRow(_ title: String, hint: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).font(.system(size: 12)).foregroundStyle(.white)
                Spacer()
                if let hint {
                    Text(hint).font(.system(size: 11)).foregroundStyle(.white.opacity(0.4))
                }
            }
            .padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func plain(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 11)).foregroundStyle(.white.opacity(0.55))
        }
        .buttonStyle(.plain)
    }
}
