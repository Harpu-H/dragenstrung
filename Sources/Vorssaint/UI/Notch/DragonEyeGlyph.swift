// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Harpu-H, based on Vorssaint

import SwiftUI

/// Dragenstrung: the app's eye mark (round eye with a ring cut out), as a
/// shape that scales to any width. Height is 0.82 of the width.
struct DragonEyeShape: Shape {
    func path(in rect: CGRect) -> Path {
        // Same geometry as the icon, in a 100-wide box: half height 41,
        // corner handle 1, ring radius 26, ring width 7.5.
        let s = rect.width / 100
        let cx = rect.midX, cy = rect.midY, h = 41 * s, L = rect.minX, R = rect.maxX
        var p = Path()
        p.move(to: CGPoint(x: L, y: cy))
        p.addCurve(to: CGPoint(x: cx, y: cy - h), control1: CGPoint(x: L + s, y: cy - h * 0.9), control2: CGPoint(x: cx - 22 * s, y: cy - h))
        p.addCurve(to: CGPoint(x: R, y: cy), control1: CGPoint(x: cx + 22 * s, y: cy - h), control2: CGPoint(x: R - s, y: cy - h * 0.9))
        p.addCurve(to: CGPoint(x: cx, y: cy + h), control1: CGPoint(x: R - s, y: cy + h * 0.9), control2: CGPoint(x: cx + 22 * s, y: cy + h))
        p.addCurve(to: CGPoint(x: L, y: cy), control1: CGPoint(x: cx - 22 * s, y: cy + h), control2: CGPoint(x: L + s, y: cy + h * 0.9))
        p.closeSubpath()
        let outer = (26 + 3.75) * s, inner = (26 - 3.75) * s
        p.addEllipse(in: CGRect(x: cx - outer, y: cy - outer, width: outer * 2, height: outer * 2))
        p.addEllipse(in: CGRect(x: cx - inner, y: cy - inner, width: inner * 2, height: inner * 2))
        return p
    }
}

/// Dragenstrung: the eye in flat ember orange, shown while Keep Awake runs.
/// It breathes: a slow ember glow, like embers in a dragon's eye.
struct DragonEyeGlyph: View {
    var width: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lit = false

    var body: some View {
        DragonEyeShape()
            .fill(DragonTone.ember, style: FillStyle(eoFill: true))
            .frame(width: width, height: width * 0.82)
            .shadow(color: DragonTone.ember.opacity(lit ? 0.9 : 0.35), radius: lit ? 5 : 2)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) { lit = true }
            }
            .accessibilityHidden(true)
    }
}

/// Dragenstrung: a thin ember bar under the battery reading that fills to the
/// charge level while the Mac charges: a glowing ember gradient.
struct DragonEmberChargeBar: View {
    var percent: Int
    var charging: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.12))
                Capsule()
                    .fill(LinearGradient(colors: [Color(red: 1, green: 0.32, blue: 0), DragonTone.ember,
                                                  Color(red: 1, green: 0.78, blue: 0.35)],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * shown)
                    .shadow(color: DragonTone.ember.opacity(0.8), radius: 3)
            }
        }
        .frame(height: 2)
        .opacity(charging ? 1 : 0)
        .onAppear { update() }
        .onChange(of: percent) { update() }
        .onChange(of: charging) { update() }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func update() {
        let target = CGFloat(min(100, max(0, percent))) / 100
        if reduceMotion { shown = target; return }
        shown = 0
        withAnimation(.easeOut(duration: 1.2)) { shown = target }
    }
}
