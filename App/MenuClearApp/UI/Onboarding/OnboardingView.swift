import SwiftUI

struct OnboardingView: View {
    let coordinator: MenuClearCoordinator
    let onClose: () -> Void

    @State private var step: Int = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { idx in
                    Capsule()
                        .fill(idx <= step ? BrandTheme.coralAccent : BrandTheme.subtleBorder)
                        .frame(height: 4)
                }
            }
            .padding(.top, 14)

            HStack(spacing: 12) {
                PrecisionSweepLogoView(size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("MenuClear")
                        .font(.system(size: 16, weight: .semibold))
                    Text(String(localized: "app.subtitle"))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }

            if step == 0 {
                VStack(alignment: .leading, spacing: 10) {
                    Text(String(localized: "onboarding.step1.title"))
                        .font(.system(size: 16, weight: .semibold))
                    Text(String(localized: "onboarding.step1.body"))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 12) {
                        Image(systemName: "app.badge")
                            .foregroundStyle(.secondary)
                        Image(systemName: "arrow.left")
                            .foregroundStyle(BrandTheme.coralAccent)
                            .fontWeight(.semibold)
                        Text("⌘ + Drag")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(BrandTheme.coralAccent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(BrandTheme.coralSoft, in: Capsule())
                        Image(systemName: "chevron.left")
                            .fontWeight(.bold)
                        Image(systemName: "wifi")
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(BrandTheme.titaniumCardFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(BrandTheme.subtleBorder, lineWidth: 0.75)
                    )
                }
            } else if step == 1 {
                VStack(alignment: .leading, spacing: 10) {
                    Text(String(localized: "onboarding.step2.title"))
                        .font(.system(size: 16, weight: .semibold))
                    Text(String(localized: "onboarding.step2.body"))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.shield.fill")
                            .foregroundStyle(BrandTheme.privacyGreen)
                        Text("\(String(localized: "advanced.tier2.title")): \(String(localized: "advanced.tier2.never"))")
                            .font(.system(size: 12.5, weight: .medium))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(BrandTheme.privacyGreen.opacity(0.13), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text(String(localized: "onboarding.step3.title"))
                        .font(.system(size: 16, weight: .semibold))
                    Text(String(localized: "onboarding.step3.body"))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 12) {
                        shortcutTile(keys: "⌘⇧M", label: String(localized: "menu.search"))
                        shortcutTile(keys: "⌘⇧P", label: String(localized: "menu.privacy"))
                    }
                }
            }

            Spacer()

            HStack {
                if step == 1 {
                    Button(String(localized: "onboarding.skip")) {
                        step = 2
                    }
                    .buttonStyle(.bordered)
                }
                Spacer()
                if step == 0 {
                    Button(String(localized: "onboarding.next")) {
                        step = 1
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(BrandTheme.coralAccent)
                } else if step == 1 {
                    Button(String(localized: "advanced.tier1.grant")) {
                        coordinator.catalogEngine.requestPermissionPrompt()
                        step = 2
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(BrandTheme.coralAccent)
                } else {
                    Button(String(localized: "onboarding.finish")) {
                        coordinator.config.hasCompletedOnboarding = true
                        coordinator.saveConfig()
                        coordinator.refreshPermissionFlags()
                        onClose()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(BrandTheme.coralAccent)
                }
            }
        }
        .padding(24)
        .frame(width: 490, height: 370)
    }

    private func shortcutTile(keys: String, label: String) -> some View {
        VStack(spacing: 6) {
            KeycapBadge(text: keys)
            Text(label)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 8)
        .background(BrandTheme.titaniumCardFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(BrandTheme.subtleBorder, lineWidth: 0.75)
        )
    }
}
