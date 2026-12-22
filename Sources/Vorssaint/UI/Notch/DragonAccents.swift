// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Harpu-H, based on Vorssaint

import SwiftUI

/// Dragenstrung: the app's mark from the menu bar (icon B): an almond eye
/// outline with a vertical slit pupil. Height is 0.64 of the width.
struct DragonSlitEyeShape: Shape {
    func path(in rect: CGRect) -> Path {
        let s = rect.width / 100, cx = rect.midX, cy = rect.midY
        let h = rect.height / 2, L = rect.minX, R = rect.maxX
        var p = Path()
        p.move(to: CGPoint(x: L, y: cy))
        p.addCurve(to: CGPoint(x: cx, y: cy - h), control1: CGPoint(x: L + s, y: cy - h * 0.9), control2: CGPoint(x: cx - 28 * s, y: cy - h))
        p.addCurve(to: CGPoint(x: R, y: cy), control1: CGPoint(x: cx + 28 * s, y: cy - h), control2: CGPoint(x: R - s, y: cy - h * 0.9))
        p.addCurve(to: CGPoint(x: cx, y: cy + h), control1: CGPoint(x: R - s, y: cy + h * 0.9), control2: CGPoint(x: cx + 28 * s, y: cy + h))
        p.addCurve(to: CGPoint(x: L, y: cy), control1: CGPoint(x: cx - 28 * s, y: cy + h), control2: CGPoint(x: L + s, y: cy + h * 0.9))
        p.closeSubpath()
        return p
    }
}

/// Dragenstrung: the slit-eye mark, outline plus pupil, in one colour.
struct DragonSlitEye: View {
    var width: CGFloat
    var color: Color = DragonTone.ember

    var body: some View {
        let height = width * 0.64
        ZStack {
            DragonSlitEyeShape().stroke(color, style: StrokeStyle(lineWidth: max(1, width * 0.09), lineJoin: .round))
            DragonPupil().fill(color).frame(width: width * 0.16, height: height * 0.78)
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }
}

/// A tall pointed pupil.
struct DragonPupil: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.midX, y: rect.maxY), control: CGPoint(x: rect.maxX + rect.width * 0.3, y: rect.midY))
        p.addQuadCurve(to: CGPoint(x: rect.midX, y: rect.minY), control: CGPoint(x: rect.minX - rect.width * 0.3, y: rect.midY))
        return p
    }
}

/// Dragenstrung: one dragon scale, a diamond. Used as a playhead and as the
/// mark under the open tab.
struct DragonDiamond: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        p.closeSubpath()
        return p
    }
}

/// Dragenstrung: the backdrop of the open music views: a glow of the cover's
/// colour from the cover's corner, with faint scales over it.
struct DragonBackdrop: View {
    var tint: NotchArtworkTint?
    var scaleWidth: CGFloat = 20

    var body: some View {
        let album = DragonTone.album(tint)
        ZStack {
            RadialGradient(colors: [album.opacity(tint == nil ? 0.06 : 0.28), .clear],
                           center: .topLeading, startRadius: 0, endRadius: 360)
            RadialGradient(colors: [dragonAccent(tint).opacity(0.14), .clear],
                           center: .bottomTrailing, startRadius: 0, endRadius: 300)
            DragonScales(color: album, opacity: 0.12, scaleWidth: scaleWidth)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .animation(.smooth(duration: 0.6), value: tint)
    }
}

extension View {
    /// Dragenstrung: a soft glow of the cover's colour around album art.
    func dragonCoverGlow(_ tint: NotchArtworkTint?, radius: CGFloat = 14) -> some View {
        shadow(color: DragonTone.album(tint).opacity(tint == nil ? 0 : 0.55), radius: radius)
    }
}
