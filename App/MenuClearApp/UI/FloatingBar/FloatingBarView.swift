import AppKit
import MenuClearCore
import SwiftUI

struct FloatingBarView: View {
    let coordinator: MenuClearCoordinator
    @State private var hoveredItemID: String?

    private var hiddenItems: [MenuBarItemDescriptor] {
        coordinator.discoveredItems.filter { $0.zone == .hidden }
    }

    private var useTwoRows: Bool {
        coordinator.config.twoRowOverflowEnabled && hiddenItems.count > 9
    }

    var body: some View {
        HStack(spacing: 6) {
            if !coordinator.hasAccessibilityPermission {
                HStack(spacing: 10) {
                    Image(systemName: "hand.raised.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(BrandTheme.glacialAccent)
                    Text(String(localized: "floating.need_ax"))
                        .font(.system(size: 12, weight: .medium))
                        .fixedSize(horizontal: true, vertical: false)
                    Button(String(localized: "advanced.tier1.grant")) {
                        coordinator.requestAccessibilityAccess()
                        coordinator.collapseBar()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(BrandTheme.glacialAccent)
                    .controlSize(.small)
                }
                .padding(.horizontal, 6)
            } else if hiddenItems.isEmpty {
                HStack(spacing: 8) {
                    Text(String(localized: "floating.empty"))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Button(String(localized: "tab.layout")) {
                        coordinator.collapseBar()
                        coordinator.onOpenSettings?()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                .padding(.horizontal, 6)
            } else if useTwoRows {
                let columns = Array(repeating: GridItem(.fixed(34), spacing: 4), count: min(10, max(5, (hiddenItems.count + 1) / 2)))
                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach(hiddenItems) { item in
                        iconButton(for: item)
                    }
                }
            } else {
                HStack(spacing: 4) {
                    ForEach(hiddenItems) { item in
                        iconButton(for: item)
                    }
                }
            }

            Divider()
                .frame(height: 20)
                .padding(.horizontal, 2)

            HStack(spacing: 2) {
                utilityButton(
                    symbol: "square.grid.2x2",
                    active: false,
                    helpText: String(localized: "tab.layout")
                ) {
                    coordinator.collapseBar()
                    coordinator.onOpenSettings?()
                }
                utilityButton(
                    symbol: "checkmark.shield",
                    active: coordinator.expansionState == .privacyCleared,
                    helpText: String(localized: "menu.privacy")
                ) {
                    coordinator.togglePrivacyClear()
                }
                utilityButton(
                    symbol: "magnifyingglass",
                    active: false,
                    helpText: String(localized: "menu.search")
                ) {
                    coordinator.collapseBar()
                    coordinator.openCommandPalette()
                }
                utilityButton(
                    symbol: "xmark",
                    active: false,
                    helpText: String(localized: "floating.close")
                ) {
                    coordinator.collapseBar()
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .modifier(FloatingSurfaceShape(isTwoRow: useTwoRows))
        .padding(4)
    }

    @ViewBuilder
    private func iconButton(for item: MenuBarItemDescriptor) -> some View {
        let liveImg = coordinator.livePixelIcons[item.id]
        let displayImg = liveImg ?? coordinator.catalogEngine.icon(for: item)
        let isHovered = hoveredItemID == item.id

        RightClickableItemView(
            onLeftClick: { coordinator.triggerMenuBarItem(item, rightClick: false) },
            onRightClick: { coordinator.triggerMenuBarItem(item, rightClick: true) }
        ) {
            Image(nsImage: displayImg)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: liveImg != nil ? min(44, max(22, displayImg.size.width)) : 20, height: 20)
                .frame(minWidth: 32, minHeight: 32)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(isHovered ? BrandTheme.cardFill.opacity(2.2) : .clear)
                )
        }
        .onHover { hovering in
            hoveredItemID = hovering ? item.id : (hoveredItemID == item.id ? nil : hoveredItemID)
        }
        .help(item.displaySubtitle.isEmpty ? item.displayName : "\(item.displayName) · \(item.displaySubtitle)")
    }

    private func utilityButton(symbol: String, active: Bool, helpText: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(active ? BrandTheme.glacialAccent : .secondary)
                .frame(width: 28, height: 28)
                .background(
                    Circle()
                        .fill(active ? BrandTheme.glacialSoft : .clear)
                )
        }
        .buttonStyle(.plain)
        .help(helpText)
    }
}

private struct FloatingSurfaceShape: ViewModifier {
    let isTwoRow: Bool

    func body(content: Content) -> some View {
        if isTwoRow {
            content.adaptiveGlassRounded(cornerRadius: 18)
        } else {
            content.adaptiveGlassCapsule()
        }
    }
}

/// Bridges SwiftUI item click + secondary right-click cleanly inside non-activating NSPanel.
private struct RightClickableItemView<Content: View>: NSViewRepresentable {
    let onLeftClick: () -> Void
    let onRightClick: () -> Void
    @ViewBuilder let content: () -> Content

    func makeNSView(context: Context) -> RightClickContainerView<Content> {
        let view = RightClickContainerView(rootView: content())
        view.onLeftClick = onLeftClick
        view.onRightClick = onRightClick
        return view
    }

    func updateNSView(_ nsView: RightClickContainerView<Content>, context: Context) {
        nsView.hosting.rootView = content()
        nsView.onLeftClick = onLeftClick
        nsView.onRightClick = onRightClick
    }
}

private final class RightClickContainerView<Content: View>: NSView {
    let hosting: NSHostingView<Content>
    var onLeftClick: (() -> Void)?
    var onRightClick: (() -> Void)?

    init(rootView: Content) {
        self.hosting = NSHostingView(rootView: rootView)
        super.init(frame: .zero)
        hosting.translatesAutoresizingMaskIntoConstraints = false
        addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.leadingAnchor.constraint(equalTo: leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: trailingAnchor),
            hosting.topAnchor.constraint(equalTo: topAnchor),
            hosting.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var intrinsicContentSize: NSSize { hosting.intrinsicContentSize }

    /// Crucial for non-activating NSPanel: ensures single-click triggers immediately without needing focus first.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseUp(with event: NSEvent) {
        if event.modifierFlags.contains(.control) {
            onRightClick?()
        } else {
            onLeftClick?()
        }
    }

    override func rightMouseUp(with event: NSEvent) {
        onRightClick?()
    }
}
