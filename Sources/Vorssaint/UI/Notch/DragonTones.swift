// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Harpu-H, based on Vorssaint

import SwiftUI

/// Dragenstrung: the two accents of the redesign, in one place.
/// - album: the cover's own colour, for anything about the music (bars,
///   progress). Covers with no colour fall back to soft white.
/// - ember: #FF8A00, only for things that are on or live (a toggle that is
///   on, the keep-awake eye, the charging fill).
enum DragonTone {
    static let ember = NotchArtworkTint.ember.color

    static func album(_ tint: NotchArtworkTint?) -> Color {
        tint?.color ?? Color.white.opacity(0.85)
    }
}
