// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Harpu-H, based on Vorssaint

import AppKit
import CoreServices

/// Dragenstrung: the heart beside the transport. Apple Music's "favorited"
/// switch on its current track, read and set through Apple Events addressed
/// to the player's PID, with the same Automation consent the playback
/// buttons and shuffle use. Other players are not offered the heart.
/// Like shuffle, it is read only while the music page is open.
final class DragonFavoriteService: ObservableObject {
    static let shared = DragonFavoriteService()
    static let musicBundle = "com.apple.Music"
    /// Music's scripting dictionary: `current track` and the track's `favorited`
    /// (formerly `loved`), both under these codes.
    private static let currentTrackCode: OSType = 0x7054_726B // 'pTrk'
    private static let favoritedCode: OSType = 0x704C_6F76    // 'pLov'

    @Published private(set) var target: NotchMusicAutomation.Target?
    @Published private(set) var access: NotchMusicAutomation.Access?
    /// Nil until the player answers, or while it has not been allowed to.
    @Published private(set) var favorited: Bool?
    @Published private(set) var pending = false
    @Published private(set) var requestingAccess = false
    private let queue = DispatchQueue(label: "com.dragenstrung.notch-favorite", qos: .utility)
    private var generation = UUID()
    private var switchID = UUID()
    private var open = false

    private init() {}

    /// Apple Music only, and either answering or able to be allowed to.
    var isOffered: Bool {
        guard target != nil else { return false }
        return access == .consent || (access == .granted && favorited != nil)
    }

    /// Runs when the page opens and whenever its song or player changes,
    /// since the heart can also be set in Music itself.
    func refresh(for playback: NotchPlayback?) {
        let next = playback.flatMap { $0.track.appBundleIdentifier == Self.musicBundle ? NotchMusicAutomation.Target($0) : nil }
        let requested = UUID()
        generation = requested
        open = true
        if target != next { target = nil; access = nil; favorited = nil; pending = false; switchID = UUID() }
        guard let next else { return }
        queue.async { [weak self] in
            let access = NotchMusicAutomation.access(to: next)
            let state = access == .granted ? Self.read(next) : nil
            DispatchQueue.main.async {
                guard let self, self.generation == requested else { return }
                self.target = next
                self.access = access
                self.favorited = state
            }
        }
    }

    /// The first press on a player not yet allowed asks for consent only;
    /// the next one sets the heart.
    func toggle() {
        guard !pending, !requestingAccess, let target, target.isCurrent else { return }
        if access == .consent { requestAccess(target); return }
        guard access == .granted, let current = favorited else { return }
        pending = true
        let id = UUID()
        switchID = id
        queue.async { [weak self] in
            let sent = Self.write(!current, to: target)
            let state = sent ? Self.read(target) : nil
            DispatchQueue.main.async {
                guard let self, self.switchID == id else { return }
                self.pending = false
                guard self.target == target else { return }
                self.favorited = state ?? (sent ? !current : current)
                if !sent { self.refresh(for: NotchMusicService.shared.playback) }
            }
        }
    }

    func stop() {
        open = false
        generation = UUID()
        switchID = UUID()
        target = nil
        access = nil
        favorited = nil
        pending = false
    }

    private func requestAccess(_ target: NotchMusicAutomation.Target) {
        requestingAccess = true
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            if target.isCurrent { _ = AppleScriptRunner.consentToAutomate(bundleID: target.bundleIdentifier) }
            DispatchQueue.main.async {
                guard let self else { return }
                self.requestingAccess = false
                guard self.open else { return }
                // The playback buttons and shuffle share this consent.
                NotchMusicService.shared.refreshAutomation()
                NotchShuffleService.shared.refresh(for: NotchMusicService.shared.playback)
                self.refresh(for: NotchMusicService.shared.playback)
            }
        }
    }

    // MARK: - Apple Events

    /// `favorited of current track`, or nil when Music cannot be asked or the
    /// current item has no such switch (a radio station, for one).
    private static func read(_ target: NotchMusicAutomation.Target) -> Bool? {
        guard target.isCurrent, NotchMusicAutomation.access(to: target) == .granted,
              let event = event(kAEGetData, target: target),
              let reply = try? event.sendEvent(options: [.waitForReply, .neverInteract, .dontRecord], timeout: 1),
              (reply.paramDescriptor(forKeyword: keyErrorNumber)?.int32Value ?? 0) == 0 else { return nil }
        return NotchMusicAutomation.shuffleState(in: reply)
    }

    private static func write(_ value: Bool, to target: NotchMusicAutomation.Target) -> Bool {
        guard target.isCurrent, NotchMusicAutomation.access(to: target) == .granted,
              let event = event(kAESetData, target: target) else { return false }
        event.setParam(NSAppleEventDescriptor(boolean: value), forKeyword: keyAEData)
        guard let reply = try? event.sendEvent(options: [.waitForReply, .neverInteract, .dontRecord], timeout: 1) else { return false }
        return (reply.paramDescriptor(forKeyword: keyErrorNumber)?.int32Value ?? 0) == 0
    }

    private static func event(_ eventID: AEEventID, target: NotchMusicAutomation.Target) -> NSAppleEventDescriptor? {
        guard target.pid > 0,
              let track = property(currentTrackCode, of: NSAppleEventDescriptor.null()),
              let favorited = property(favoritedCode, of: track) else { return nil }
        let event = NSAppleEventDescriptor(eventClass: kAECoreSuite, eventID: eventID,
                                           targetDescriptor: NSAppleEventDescriptor(processIdentifier: target.pid),
                                           returnID: AEReturnID(kAutoGenerateReturnID),
                                           transactionID: AETransactionID(kAnyTransactionID))
        event.setParam(favorited, forKeyword: keyDirectObject)
        return event
    }

    /// One property of a container, as an object specifier.
    private static func property(_ code: OSType, of container: NSAppleEventDescriptor) -> NSAppleEventDescriptor? {
        let specifier = NSAppleEventDescriptor.record()
        specifier.setDescriptor(NSAppleEventDescriptor(typeCode: typeProperty), forKeyword: AEKeyword(keyAEDesiredClass))
        specifier.setDescriptor(NSAppleEventDescriptor(enumCode: OSType(formPropertyID)), forKeyword: AEKeyword(keyAEKeyForm))
        specifier.setDescriptor(NSAppleEventDescriptor(typeCode: code), forKeyword: AEKeyword(keyAEKeyData))
        specifier.setDescriptor(container, forKeyword: AEKeyword(keyAEContainer))
        return specifier.coerce(toDescriptorType: typeObjectSpecifier)
    }
}
