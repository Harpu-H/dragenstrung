// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Harpu-H, based on Vorssaint

import SwiftUI

/// Dragenstrung: the notification pill under the notch, in the song pill's
/// look: black capsule, faint scales, thin rim. App icon on the left; the
/// title with the app name in ember across from it, one line of message below.
struct DragonNotificationPillView: View {
    @ObservedObject var model: DragonNotificationPillModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .top) {
            if model.shown, let item = model.displayed {
                DragonNotificationPill(item: item, expanded: model.expanded)
                    .fixedSize()
                    .transition(reduceMotion ? .opacity : .dragonFromNotch)
            }
        }
        .padding(.top, DragonPillRoom.gap)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

/// Room around a pill inside its panel, so a bounce or hover is never cut off.
/// The panel's top edge is the notch's lower edge: a pill slides out from there.
enum DragonPillRoom {
    static let gap: CGFloat = 6
    static let side: CGFloat = 28
    static let notificationWidth: CGFloat = 370
    static let bottom: CGFloat = 16
    static let show = Animation.spring(response: 0.55, dampingFraction: 0.62)
    static let expand = Animation.spring(response: 0.4, dampingFraction: 0.78)
    static let hide = Animation.spring(response: 0.42, dampingFraction: 0.95)
    /// The panel stays this long after leaving starts.
    static let hideTime: TimeInterval = 0.6
}

/// Slides out from behind the notch as a small solid capsule and springs to
/// full size. Leaving runs back in, softening on the way.
struct DragonNotchGrow: ViewModifier {
    let progress: CGFloat
    var softens = false
    func body(content: Content) -> some View {
        content
            .scaleEffect(x: 0.32 + 0.68 * progress, y: 0.5 + 0.5 * progress, anchor: .top)
            .offset(y: (1 - progress) * -30)
            .blur(radius: softens ? max(0, 1 - progress) * 5 : 0)
    }
}

extension AnyTransition {
    /// Shared by the song pill and the notification pill.
    static var dragonFromNotch: AnyTransition {
        .asymmetric(
            insertion: .modifier(active: DragonNotchGrow(progress: 0), identity: DragonNotchGrow(progress: 1)),
            removal: .modifier(active: DragonNotchGrow(progress: 0, softens: true),
                               identity: DragonNotchGrow(progress: 1, softens: true)))
    }
}

/// Heights of the text at one message line and in full.
private struct DragonPillTextHeights: PreferenceKey {
    struct Value: Equatable { var compact: CGFloat = 0, full: CGFloat = 0 }
    static let defaultValue = Value()
    static func reduce(value: inout Value, nextValue: () -> Value) {
        let next = nextValue()
        value.compact = max(value.compact, next.compact)
        value.full = max(value.full, next.full)
    }
}

private struct DragonNotificationPill: View {
    let item: NotchSystemNotification
    /// Hovered long enough: the pill is a card with the whole message.
    let expanded: Bool
    @State private var hovered = false
    @State private var settled = false
    @State private var heights = DragonPillTextHeights.Value()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let iconSize: CGFloat = 30
    private static let inset: CGFloat = 9

    var body: some View {
        let content = item.content
        let shape = RoundedRectangle(cornerRadius: expanded ? 22 : 25, style: .continuous)
        Button {
            DragonNotificationPillController.shared.activate()
        } label: {
            // Phone-style layout: the title with the app name across from it,
            // then the message; even padding keeps text out of the curve.
            HStack(alignment: expanded ? .top : .center, spacing: 10) {
                NotchNotificationAppIcon(app: content.app, size: Self.iconSize)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .scaleEffect(settled ? 1 : 0.5)
                    .opacity(settled ? 1 : 0)
                // Both lengths are laid out; the card's height uncovers the long one.
                ZStack(alignment: .topLeading) {
                    text(full: false).opacity(expanded ? 0 : 1)
                    text(full: true).opacity(expanded ? 1 : 0)
                }
                .frame(height: expanded ? heights.full : heights.compact, alignment: .top)
                .opacity(settled ? 1 : 0)
                .offset(y: settled ? 0 : 4)
            }
            .padding(.leading, 10)
            .padding(.trailing, 20)
            .padding(.vertical, Self.inset)
            .frame(width: DragonPillRoom.notificationWidth, alignment: .leading)
            .background {
                ZStack {
                    shape.fill(.black)
                    DragonScales(color: .white, opacity: 0.14, scaleWidth: 10, fades: false)
                }
            }
            .clipShape(shape)
            .overlay(shape.strokeBorder(DragonTone.ember.opacity(hovered ? 0.55 : 0.25), lineWidth: 0.5))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .scaleEffect(hovered && !expanded && !reduceMotion ? 1.03 : 1, anchor: .top)
        .onPreferenceChange(DragonPillTextHeights.self) { new in
            heights = new
            DragonNotificationPillController.shared.heightsChanged(
                compact: max(new.compact, Self.iconSize) + Self.inset * 2,
                full: max(new.full, Self.iconSize) + Self.inset * 2)
        }
        // Icon and text land a beat after the capsule; again for each new one.
        .task(id: item.id) {
            if reduceMotion { settled = true; return }
            settled = false
            try? await Task.sleep(nanoseconds: 170_000_000)
            withAnimation(.spring(response: 0.42, dampingFraction: 0.6)) { settled = true }
        }
        .onHover { inside in
            hovered = inside
            DragonNotificationPillController.shared.hoverChanged(inside)
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.7), value: hovered)
        .environment(\.colorScheme, .dark)
        .accessibilityLabel(content.accessibilityText)
    }

    private func text(full: Bool) -> some View {
        let content = item.content
        let app = content.app.isEmpty ? "Notification" : content.app
        let message = content.compactDetail
        return VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(content.title.isEmpty ? app : content.title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(full ? 2 : 1)
                Spacer(minLength: 0)
                if !content.title.isEmpty {
                    Text(app)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(DragonTone.ember)
                        .lineLimit(1)
                        .layoutPriority(1)
                }
            }
            if !message.isEmpty {
                Text(message)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.white.opacity(full ? 0.8 : 0.65))
                    .lineLimit(full ? 5 : 1)
            }
        }
        .truncationMode(.tail)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .background {
            GeometryReader { geo in
                Color.clear.preference(key: DragonPillTextHeights.self,
                                       value: full ? .init(full: geo.size.height) : .init(compact: geo.size.height))
            }
        }
    }
}
