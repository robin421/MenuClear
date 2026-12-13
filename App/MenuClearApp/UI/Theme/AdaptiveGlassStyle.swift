import AppKit
import SwiftUI

/// MenuClear Approved Brand System:
/// - Logo: C · Precision Sweep (machined dark titanium squircle + optical coral sweep blade)
/// - Accent: Titanium Monochrome + Braun Signal Coral (zero generic default blue)
enum BrandTheme {
    /// Braun Signal Coral: #F06449 (Dark) / #D6452B (Light)
    static let coralAccent = Color(nsColor: NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
            return NSColor(red: 0.941, green: 0.392, blue: 0.286, alpha: 1.0)
        } else {
            return NSColor(red: 0.839, green: 0.271, blue: 0.169, alpha: 1.0)
        }
    })

    static let coralSoft = coralAccent.opacity(0.16)
    static let coralBorder = coralAccent.opacity(0.36)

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

    static let titaniumCardFill = Color(nsColor: NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
            return NSColor.white.withAlphaComponent(0.065)
        } else {
            return NSColor.black.withAlphaComponent(0.038)
        }
    })

    static let titaniumSelectedSidebarFill = Color(nsColor: NSColor(name: nil) { appearance in
        if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
            return NSColor.white.withAlphaComponent(0.12)
        } else {
            return NSColor.white.withAlphaComponent(0.86)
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

/// Bespoke Vector Brand Mark: Logo C · Precision Sweep
/// Scales cleanly from 16pt to 1024pt with crisp optical geometry.
struct PrecisionSweepLogoView: View {
    var size: CGFloat = 34

    var body: some View {
        let corner = size * 0.235
        ZStack {
            RoundedRectangle(cornerRadius: corner, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.165, green: 0.176, blue: 0.200),
                            Color(red: 0.078, green: 0.086, blue: 0.102)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: max(0.75, size * 0.024))
                )

            // Inner architectural menu bar track
            Capsule()
                .fill(Color.white.opacity(0.065))
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: max(0.6, size * 0.019)))
                .frame(width: size * 0.69, height: size * 0.31)

            // Muted receding clutter dots on left
            HStack(spacing: size * 0.06) {
                Circle().fill(Color.white.opacity(0.22)).frame(width: size * 0.068, height: size * 0.068)
                Circle().fill(Color.white.opacity(0.40)).frame(width: size * 0.068, height: size * 0.068)
                Spacer()
                Circle()
                    .fill(Color(red: 1.0, green: 0.471, blue: 0.353))
                    .frame(width: size * 0.106, height: size * 0.106)
            }
            .frame(width: size * 0.50)

            // Diagonal optical coral sweep blade
            Path { path in
                path.move(to: CGPoint(x: size * 0.555, y: size * 0.205))
                path.addLine(to: CGPoint(x: size * 0.460, y: size * 0.795))
            }
            .stroke(
                LinearGradient(
                    colors: [
                        Color(red: 1.0, green: 0.471, blue: 0.353),
                        Color(red: 0.820, green: 0.239, blue: 0.141)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                style: StrokeStyle(lineWidth: max(1.6, size * 0.056), lineCap: .round)
            )
        }
        .frame(width: size, height: size)
        .shadow(color: Color.black.opacity(0.28), radius: size * 0.14, y: size * 0.06)
    }
}

/// Adaptive Surface Modifier:
/// - macOS 26 Tahoe: Native SwiftUI Liquid Glass (`.glassEffect(.regular, in:)`)
/// - macOS 15 Sequoia: Graceful `.ultraThinMaterial` + 0.5pt specular border + elevation shadow
struct AdaptiveGlassSurface<S: InsettableShape>: ViewModifier {
    let shape: S
    let interactive: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content
                .glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
                .shadow(color: Color.black.opacity(0.26), radius: 22, y: 10)
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .overlay(
                    shape
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.75)
                )
                .shadow(color: Color.black.opacity(0.28), radius: 20, y: 10)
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

/// Reusable Titanium Settings Card Container
struct TitaniumGroupCard<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .background(BrandTheme.titaniumCardFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(BrandTheme.subtleBorder, lineWidth: 0.75)
        )
    }
}

/// Small keyboard shortcut badge matching prototype aesthetic
struct KeycapBadge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium, design: .rounded))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(BrandTheme.titaniumCardFill, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(BrandTheme.subtleBorder, lineWidth: 0.75)
            )
    }
}
