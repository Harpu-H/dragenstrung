// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Harpu-H, based on Vorssaint

import AppKit
import Combine
import SwiftUI

/// Dragenstrung: the notification pill. When a notification arrives, a black
/// capsule drops out under the notch with the app's icon, app name and title,
/// and one line of the message. It stays five seconds; the pointer over it
/// pauses that. A click opens the app. A newer one takes its place.
/// It hides while the notch is open or peeking, so it never covers the island;
/// the song pill stays away while this one shows.
final class DragonNotificationPillController {
    static let shared = DragonNotificationPillController()

    private static let duration: TimeInterval = 5

    let model = DragonNotificationPillModel()
    private var panel: NSPanel?
    private var cancellables = Set<AnyCancellable>()
    private var endWork: DispatchWorkItem?
    private var hideWork: DispatchWorkItem?
    private var deadline: Date?
    /// Time left while the timer is stopped.
    private var remaining: TimeInterval = DragonNotificationPillController.duration
    private var hovering = false
    private var blocked = false
    private var compactHeight: CGFloat = 48
    private var fullHeight: CGFloat = 48
    /// The panel has the card's height, from before it opens until it has closed.
    private var roomy = false
    private var expandWork: DispatchWorkItem?
    private var shrinkWork: DispatchWorkItem?
    /// Long enough that a pointer passing by does not open the card.
    private static let expandDelay: TimeInterval = 0.3

    private init() {
        let notch = NotchService.shared
        Publishers.Merge3(notch.$expanded.map { _ in () }, notch.$peeking.map { _ in () },
                          notch.$hiddenInFullscreen.map { _ in () })
            .merge(with: NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification).map { _ in () })
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.refresh() }
            .store(in: &cancellables)
    }

    /// Showing now, or waiting out its time behind the open notch.
    var isActive: Bool { model.item != nil }

    /// A new arrival replaces the one shown and starts the time again.
    /// Under the pointer, a replacement stays paused like the one before.
    /// False when nothing could show it, so the native banner stays.
    @discardableResult
    func present(_ item: NotchSystemNotification) -> Bool {
        // Not while the island is away (suspended, locked, hidden in full screen).
        guard NotchService.shared.acceptsSystemFeedback else { return false }
        endWork?.cancel(); endWork = nil
        remaining = Self.duration
        collapse()
        withAnimation(.easeInOut(duration: 0.2)) { model.item = item; model.displayed = item }
        refresh()
        if hovering { scheduleExpand() }
        return true
    }

    /// Drops the pill at once, as when the screen locks.
    func clear() {
        if model.item != nil { end() }
        // No way out animation here: nothing of it may stay on a locked screen.
        hideWork?.cancel(); hideWork = nil
        model.shown = false
        model.displayed = nil
        resetCard()
        panel?.orderOut(nil)
    }

    func hoverChanged(_ inside: Bool) {
        guard model.item != nil, inside != hovering else { return }
        hovering = inside
        // Leaving the pill gives it a short while more.
        if !inside { remaining = 2 }
        updateTimer()
        if inside { scheduleExpand() } else { collapse() }
    }

    // MARK: Card

    private func scheduleExpand() {
        expandWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.expand() }
        expandWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.expandDelay, execute: work)
    }

    /// Opens only when the pill is holding text back.
    private func expand() {
        expandWork = nil
        guard hovering, model.shown, !model.expanded, fullHeight > compactHeight + 1 else { return }
        shrinkWork?.cancel(); shrinkWork = nil
        roomy = true
        if let panel { place(panel) }
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : DragonPillRoom.expand) { model.expanded = true }
    }

    private func collapse() {
        expandWork?.cancel(); expandWork = nil
        guard model.expanded else { return }
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : DragonPillRoom.hide) { model.expanded = false }
        shrinkWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.model.expanded else { return }
            self.shrinkWork = nil
            self.roomy = false
            if let panel = self.panel { self.place(panel) }
        }
        shrinkWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + DragonPillRoom.hideTime, execute: work)
    }

    /// Back to a pill without animation, for when nothing is on screen.
    private func resetCard() {
        expandWork?.cancel(); expandWork = nil
        shrinkWork?.cancel(); shrinkWork = nil
        roomy = false
        if model.expanded { model.expanded = false }
    }

    func activate() {
        guard let item = model.item else { return }
        end()
        let service = NotchNotificationService.shared
        // Gone from the list already, or another opening busy: just let it go.
        guard service.items.contains(where: { $0.id == item.id }), service.openingID == nil else { return }
        service.open(item.id) { result in
            // No way back to the app: show the list instead.
            if result == .unavailable || result == .uncertain { NotchService.shared.open(.notifications) }
        }
    }

    /// The view reports the pill's height and the card's; the panel follows.
    func heightsChanged(compact: CGFloat, full: CGFloat) {
        guard compact != compactHeight || full != fullHeight else { return }
        compactHeight = compact
        fullHeight = full
        if let panel { place(panel) }
    }

    /// Runs only while the pill is on screen and not under the pointer.
    private func updateTimer() {
        let runs = model.item != nil && !hovering && !blocked
        if runs, endWork == nil {
            deadline = Date().addingTimeInterval(remaining)
            let work = DispatchWorkItem { [weak self] in self?.end() }
            endWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + remaining, execute: work)
        } else if !runs, let work = endWork {
            work.cancel(); endWork = nil
            remaining = max(0, deadline?.timeIntervalSinceNow ?? 0)
        }
    }

    private func end() {
        endWork?.cancel(); endWork = nil
        deadline = nil; remaining = Self.duration; hovering = false
        expandWork?.cancel(); expandWork = nil
        model.item = nil
        refresh()
    }

    private func refresh() {
        let notch = NotchService.shared
        let nowBlocked = notch.expanded || notch.peeking || notch.hiddenInFullscreen
        if nowBlocked != blocked {
            blocked = nowBlocked
            if blocked {
                // Paused behind the open notch. The view leaves without a
                // hover exit, so the hover ends here too.
                hovering = false
                expandWork?.cancel(); expandWork = nil
                updateTimer()
                remaining = max(remaining, 2)
            }
        }
        updateTimer()
        apply(show: model.item != nil && !blocked)
        if model.active != (model.item != nil) { model.active = model.item != nil }
    }

    private var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    private func apply(show: Bool) {
        if show {
            hideWork?.cancel(); hideWork = nil
            if !model.shown { resetCard() }
            let panel = self.panel ?? makePanel()
            place(panel)
            if !panel.isVisible { panel.orderFrontRegardless() }
            if !model.shown {
                withAnimation(reduceMotion ? .easeOut(duration: 0.2) : DragonPillRoom.show) {
                    model.shown = true
                }
            }
        } else if model.shown {
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : DragonPillRoom.hide) { model.shown = false }
            let work = DispatchWorkItem { [weak self] in
                guard let self, !self.model.shown else { return }
                self.hideWork = nil
                self.panel?.orderOut(nil)
                self.resetCard()
                if self.model.item == nil { self.model.displayed = nil }
            }
            hideWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + DragonPillRoom.hideTime, execute: work)
        } else if panel?.isVisible == true, hideWork == nil {
            panel?.orderOut(nil)
        }
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: true)
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.animationBehavior = .none
        // Kept out of screen recordings unless the notch itself is shown in them.
        panel.sharingType = NotchSupport.showsInCaptures() ? .readOnly : .none
        let host = DragonClickThroughHost(rootView: DragonNotificationPillView(model: model))
        host.sizingOptions = []
        panel.contentView = host
        self.panel = panel
        return panel
    }

    private func place(_ panel: NSPanel) {
        // The island's own display, else a notched one, else the main one.
        let island = NotchService.shared.dragonDisplayID
        guard let screen = NSScreen.screens.first(where: { island != nil && $0.notchDisplayID == island })
                ?? NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 })
                ?? NSScreen.main ?? NSScreen.screens.first else { return }
        let visible = screen.visibleFrame
        let width = min(DragonPillRoom.notificationWidth + DragonPillRoom.side * 2, visible.width - 40).rounded(.up)
        let height = ((roomy ? fullHeight : compactHeight) + DragonPillRoom.gap + DragonPillRoom.bottom).rounded(.up)
        let menuBar = NSStatusBar.system.thickness
        let top = screen.frame.maxY - max(screen.safeAreaInsets.top, menuBar, screen.frame.maxY - visible.maxY)
        let frame = NSRect(x: (screen.frame.midX - width / 2).rounded(),
                           y: (top - height).rounded(),
                           width: width, height: height)
        if panel.frame != frame { panel.setFrame(frame, display: panel.isVisible) }
    }
}

/// Dragenstrung: what the notification pill shows.
final class DragonNotificationPillModel: ObservableObject {
    @Published var item: NotchSystemNotification?
    /// What the view draws. Outlives `item` until the way out has finished.
    @Published var displayed: NotchSystemNotification?
    @Published var shown = false
    /// Open as a card with the whole message.
    @Published var expanded = false
    /// True while a notification holds the place under the notch.
    @Published var active = false
}

/// Takes the first click, so the pill works without activating the app.
private final class DragonClickThroughHost<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
