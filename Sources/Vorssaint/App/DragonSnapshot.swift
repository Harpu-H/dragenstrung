// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Harpu-H, based on Vorssaint

// Dragenstrung: compiled only with -D DRAGON_SNAPSHOT; normal builds have no hook.
#if DRAGON_SNAPSHOT
import AppKit

/// Dragenstrung: a local design-check hook. Another process on this Mac can
/// post a distributed notification to open a notch page or the menu panel and
/// save pictures of the app's own windows, so the look can be checked without
/// screen-recording permission. It only renders this app's windows to PNG files
/// in ~/Documents/Claude/dragenstrung-shots; it reads no input and sends nothing.
@MainActor
enum DragonSnapshot {
    static let name = Notification.Name("com.harpu.dragenstrung.snap")
    private static var observer: NSObjectProtocol?

    static func start() {
        // Off unless this Mac turns it on (dragonSnapshotHook).
        guard observer == nil, Bundle.main.bundleIdentifier == "com.harpu.dragenstrung",
              UserDefaults.standard.bool(forKey: "dragonSnapshotHook") else { return }
        observer = DistributedNotificationCenter.default().addObserver(forName: name, object: nil, queue: .main) { note in
            let command = note.object as? String ?? ""
            MainActor.assumeIsolated { handle(command) }
        }
    }

    private static func handle(_ command: String) {
        let parts = command.split(separator: ":", maxSplits: 1).map(String.init)
        let argument = parts.count > 1 ? parts[1] : ""
        switch parts.first ?? "" {
        case "open": NotchService.shared.open(NotchModule(rawValue: argument), pinned: true, takeFocus: false)
        case "panel": NotchService.shared.openAppPanel()
        case "collapse": NotchService.shared.collapse()
        case "shot": shoot(argument.isEmpty ? "shot" : argument)
        case "peek": NotchService.shared.dragonPeekForSnapshot()
        case "pill": DragonFloatingLyricsController.shared.dragonPopForSnapshot()
        case "notify": NotchNotificationService.shared.dragonInjectForSnapshot(argument)
        case "opennotifs": NotchService.shared.open(.notifications, pinned: true, takeFocus: false)
        case "settings":
            if let feature = AppFeature(rawValue: argument) {
                SettingsRouter.shared.request(feature.settingsDestination)
            } else {
                SettingsRouter.shared.page = .general
            }
            (NSApp.delegate as? AppDelegate)?.openSettingsWindow()
        default: break
        }
    }

    private static func shoot(_ label: String) {
        let folder = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Documents/Claude/dragenstrung-shots", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let safe = label.filter { $0.isLetter || $0.isNumber || $0 == "-" }
        for (index, window) in NSApp.windows.enumerated() where window.isVisible {
            guard let view = window.contentView, view.bounds.width > 20, view.bounds.height > 20,
                  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { continue }
            view.cacheDisplay(in: view.bounds, to: rep)
            guard let data = rep.representation(using: .png, properties: [:]) else { continue }
            try? data.write(to: folder.appendingPathComponent("\(safe)-\(index).png"))
        }
    }
}
#endif
