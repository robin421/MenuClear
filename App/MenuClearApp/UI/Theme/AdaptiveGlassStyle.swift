import AppKit
import SwiftUI

/// MenuClear Approved Brand System:
/// - Logo: 3 · Glacial Cascade (crystalline ice tile + layered frosted glass sliding into an azure-cyan fold pane)
/// - Accent: Glacial Cyan-Blue (#0284C7 Light / #12A8E8 Dark, luminous #0E9BF0 -> #06B6D4 gradient)
enum BrandTheme {
    /// Glacial Cyan-Blue primary accent: #12A8E8 (Dark) / #0284C7 (Light)
    static let glacialAccent = Color(nsColor: NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
            return NSColor(red: 0.071, green: 0.659, blue: 0.910, alpha: 1.0)
        } else {
            return NSColor(red: 0.008, green: 0.518, blue: 0.780, alpha: 1.0)
        }
    })

    static let glacialGradient = LinearGradient(
        colors: [
            Color(red: 0.055, green: 0.608, blue: 0.941),
            Color(red: 0.024, green: 0.714, blue: 0.831)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let glacialSoft = glacialAccent.opacity(0.14)
    static let glacialBorder = glacialAccent.opacity(0.36)

    static let privacyGreen = Color(nsColor: NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
            return NSColor(red: 0.188, green: 0.820, blue: 0.345, alpha: 1.0)
        } else {
            return NSColor(red: 0.141, green: 0.541, blue: 0.239, alpha: 1.0)
        }
    })

    static let cautionAmber = Color(nsColor: NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
            return NSColor(red: 1.0, green: 0.624, blue: 0.039, alpha: 1.0)
        } else {
            return NSColor(red: 0.698, green: 0.314, blue: 0.0, alpha: 1.0)
        }
    })

    static let cardFill = Color(nsColor: NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
            return NSColor.white.withAlphaComponent(0.065)
        } else {
            return NSColor.black.withAlphaComponent(0.035)
        }
    })

    static let subtleBorder = Color(nsColor: NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
            return NSColor.white.withAlphaComponent(0.14)
        } else {
            return NSColor.black.withAlphaComponent(0.09)
        }
    })
}

/// Bespoke Vector Brand Mark: Logo 3 · Glacial Cascade
/// Soft glacial-ice squircle with overlapping translucent panes cascading into a luminous cyan-blue fold card.
struct GlacialCascadeLogoView: View {
    var size: CGFloat = 34

    var body: some View {
        let corner = size * 0.235
        ZStack {
            // Soft glacial ice-blue base tile
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.949, green: 0.988, blue: 1.0),
                            Color(red: 0.804, green: 0.933, blue: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .strokeBorder(Color(red: 0.047, green: 0.588, blue: 0.925).opacity(0.24), lineWidth: max(0.75, size * 0.022))
                )

            // Back tucked pane
            RoundedRectangle(cornerRadius: size * 0.14, style: .continuous)
                .fill(Color(red: 0.047, green: 0.588, blue: 0.925).opacity(0.24))
                .frame(width: size * 0.375, height: size * 0.438)
                .offset(x: -size * 0.156)

            // Middle translucent pane
            RoundedRectangle(cornerRadius: size * 0.156, style: .continuous)
                .fill(Color(red: 0.047, green: 0.588, blue: 0.925).opacity(0.46))
                .frame(width: size * 0.406, height: size * 0.531)
                .offset(x: -size * 0.031)

            // Front crystal glacial cyan-blue glass pane
            RoundedRectangle(cornerRadius: size * 0.172, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.220, green: 0.839, blue: 0.933),
                            Color(red: 0.047, green: 0.588, blue: 0.925),
                            Color(red: 0.008, green: 0.361, blue: 0.769)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.172, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.62), lineWidth: max(0.7, size * 0.02))
                )
                .frame(width: size * 0.469, height: size * 0.625)
                .offset(x: size * 0.109)

            // Crisp white optical fold chevron
            Path { path in
                path.move(to: CGPoint(x: size * 0.648, y: size * 0.406))
                path.addLine(to: CGPoint(x: size * 0.547, y: size * 0.500))
                path.addLine(to: CGPoint(x: size * 0.648, y: size * 0.594))
            }
            .stroke(Color.white, style: StrokeStyle(lineWidth: max(1.6, size * 0.052), lineCap: .round, lineJoin: .round))
        }
        .frame(width: size, height: size)
        .shadow(color: Color(red: 0.008, green: 0.361, blue: 0.769).opacity(0.24), radius: size * 0.14, y: size * 0.06)
    }
}

/// Adaptive Surface Modifier:
/// - macOS 26 Tahoe: Native SwiftUI Liquid Glass (`.glassEffect(.regular, in:)`)
/// - macOS 15 Sequoia: Graceful `.ultraThinMaterial` + 0.75pt specular rim + elevation shadow
struct AdaptiveGlassSurface<S: InsettableShape>: ViewModifier {
    let shape: S
    let interactive: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content
                .glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
                .shadow(color: Color.black.opacity(0.22), radius: 22, y: 10)
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .overlay(
                    shape
                        .strokeBorder(Color.white.opacity(0.20), lineWidth: 0.75)
                )
                .shadow(color: Color.black.opacity(0.24), radius: 20, y: 10)
        }
    }
}

extension View {
    func adaptiveGlassCapsule(interactive: Bool = false) -> some View {
        modifier(AdaptiveGlassSurface(shape: Capsule(), interactive: interactive))
    }

    func adaptiveGlassRounded(cornerRadius: CGFloat = 18, interactive: Bool = false) -> some View {
        modifier(AdaptiveGlassSurface(shape: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous), interactive: interactive))
    }
}

/// Reusable Native macOS Settings Card Container
struct TitaniumGroupCard<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .background(BrandTheme.cardFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(BrandTheme.subtleBorder, lineWidth: 0.75)
        )
    }
}

/// Small keyboard shortcut badge
struct KeycapBadge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(BrandTheme.cardFill, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(BrandTheme.subtleBorder, lineWidth: 0.75)
            )
    }
}
