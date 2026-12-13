import AppKit
import MenuClearCore
import SwiftUI

struct CommandPaletteView: View {
    let coordinator: MenuClearCoordinator
    let onDismiss: () -> Void

    @State private var query: String = ""
    @State private var selectedIndex: Int = 0
    @FocusState private var inputFocused: Bool

    private var rankedItems: [SearchRankedItem] {
        coordinator.fuzzyMatcher.rank(
            items: coordinator.discoveredItems,
            query: query,
            recentIDs: coordinator.config.recentItemIDs
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(BrandTheme.glacialAccent)

                TextField(String(localized: "palette.placeholder"), text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15))
                    .focused($inputFocused)
                    .onSubmit {
                        let isShift = NSEvent.modifierFlags.contains(.shift)
                        triggerSelected(rightClick: isShift)
                    }

                KeycapBadge(text: "⌘⇧M")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)

            Divider()

            if !coordinator.hasAccessibilityPermission {
                VStack(spacing: 10) {
                    Image(systemName: "hand.raised.circle")
                        .font(.system(size: 28))
                        .foregroundStyle(BrandTheme.glacialAccent)
                    Text(String(localized: "onboarding.step2.body"))
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                    Button(String(localized: "advanced.tier1.grant")) {
                        coordinator.catalogEngine.requestPermissionPrompt()
                        onDismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(BrandTheme.glacialAccent)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if rankedItems.isEmpty {
                Text(String(localized: "palette.empty"))
                    .font(.system(size: 13))
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 3) {
                            ForEach(Array(rankedItems.enumerated()), id: \.element.item.id) { index, ranked in
                                paletteRow(ranked.item, selected: index == selectedIndex)
                                    .id(index)
                                    .onTapGesture {
                                        coordinator.triggerMenuBarItem(ranked.item, rightClick: false)
                                        onDismiss()
                                    }
                                    .onHover { hovering in
                                        if hovering { selectedIndex = index }
                                    }
                            }
                        }
                        .padding(6)
                    }
                    .onChange(of: selectedIndex) { _, newVal in
                        withAnimation(.easeOut(duration: 0.1)) {
                            proxy.scrollTo(newVal, anchor: .center)
                        }
                    }
                }
            }

            Divider()

            HStack {
                HStack(spacing: 8) {
                    KeycapBadge(text: "↑↓")
                    KeycapBadge(text: "↵")
                    KeycapBadge(text: "⇧↵")
                    KeycapBadge(text: "Esc")
                }
                Spacer()
                Text(String(localized: "palette.footer.axonly"))
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
        .frame(width: 492, height: 380)
        .adaptiveGlassRounded(cornerRadius: 20)
        .padding(4)
        .onAppear {
            inputFocused = true
            selectedIndex = 0
        }
        .onChange(of: query) { _, _ in
            selectedIndex = 0
        }
        .onKeyPress(.upArrow) {
            guard !rankedItems.isEmpty else { return .ignored }
            selectedIndex = (selectedIndex - 1 + rankedItems.count) % rankedItems.count
            return .handled
        }
        .onKeyPress(.downArrow) {
            guard !rankedItems.isEmpty else { return .ignored }
            selectedIndex = (selectedIndex + 1) % rankedItems.count
            return .handled
        }
        .onKeyPress(.escape) {
            onDismiss()
            return .handled
        }
    }

    private func triggerSelected(rightClick: Bool) {
        guard rankedItems.indices.contains(selectedIndex) else { return }
        coordinator.triggerMenuBarItem(rankedItems[selectedIndex].item, rightClick: rightClick)
        onDismiss()
    }

    @ViewBuilder
    private func paletteRow(_ item: MenuBarItemDescriptor, selected: Bool) -> some View {
        HStack(spacing: 10) {
            Image(nsImage: coordinator.catalogEngine.icon(for: item))
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 22, height: 22)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.appName)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                    if let alias = item.customAlias, !alias.isEmpty {
                        KeycapBadge(text: alias)
                    }
                }
                if !item.displaySubtitle.isEmpty {
                    Text(item.displaySubtitle)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            ZoneBadgeView(zone: item.zone)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(selected ? BrandTheme.glacialSoft : .clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(selected ? BrandTheme.glacialBorder : .clear, lineWidth: 0.75)
        )
    }
}

struct ZoneBadgeView: View {
    let zone: MenuBarZone

    var body: some View {
        let label: String
        let fg: Color
        let bg: Color
        switch zone {
        case .hidden:
            label = String(localized: "zone.hidden")
            fg = BrandTheme.glacialAccent
            bg = BrandTheme.glacialSoft
        case .alwaysHidden:
            label = String(localized: "zone.always")
            fg = BrandTheme.cautionAmber
            bg = BrandTheme.cautionAmber.opacity(0.16)
        default:
            label = String(localized: "zone.visible")
            fg = .secondary
            bg = BrandTheme.cardFill
        }

        return Text(label)
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(fg)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(bg, in: Capsule())
    }
}
