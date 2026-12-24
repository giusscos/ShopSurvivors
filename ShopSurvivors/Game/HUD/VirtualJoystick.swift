import SwiftUI

/// Joystick that covers a whole thumb area: the base jumps to wherever the thumb lands, so
/// players never have to look for it. Fills its container and rests in the bottom corner.
struct VirtualJoystick: View {
    @Binding var vector: CGVector
    var size: CGFloat = 110
    var onRight = false
    /// When true, knob snaps to center and input is ignored.
    var locked: Bool = false

    @State private var knob: CGSize = .zero
    @State private var base: CGPoint?

    var body: some View {
        GeometryReader { geo in
            let rest = CGPoint(
                x: onRight ? geo.size.width - size / 2 - 12 : size / 2 + 12,
                y: geo.size.height - size / 2 - 8
            )
            ZStack {
                Circle()
                    .fill(Theme.ink.opacity(0.45))
                    .overlay(Circle().strokeBorder(.white.opacity(0.4), lineWidth: 2.5))
                    .frame(width: size, height: size)
                Circle()
                    .fill(Theme.teal)
                    .overlay(Circle().strokeBorder(.white.opacity(0.45), lineWidth: 2))
                    .frame(width: size * 0.44, height: size * 0.44)
                    .offset(knob)
            }
            .position(base ?? rest)
            .opacity(base == nil ? 0.75 : 1)
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard !locked else { return }
                        if base == nil {
                            // Keep the whole ring on screen.
                            let r = size / 2
                            base = CGPoint(
                                x: min(max(value.startLocation.x, r), max(r, geo.size.width - r)),
                                y: min(max(value.startLocation.y, r), max(r, geo.size.height - r))
                            )
                        }
                        update(translation: value.translation)
                    }
                    .onEnded { _ in release() }
            )
        }
        .allowsHitTesting(!locked)
        .onChange(of: locked) { _, isLocked in
            if isLocked { release() }
        }
        .accessibilityHidden(true)
    }

    private func update(translation: CGSize) {
        let reach = size * 0.32
        var dx = translation.width, dy = translation.height
        let length = hypot(dx, dy)
        guard length >= 6 else {
            knob = .zero
            vector = .zero
            return
        }
        if length > reach {
            dx = dx / length * reach
            dy = dy / length * reach
        }
        knob = CGSize(width: dx, height: dy)
        // SpriteKit Y is up; SwiftUI drag Y is down
        vector = CGVector(dx: dx / reach, dy: -dy / reach)
    }

    private func release() {
        knob = .zero
        base = nil
        vector = .zero
    }
}
