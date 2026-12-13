import AppKit
import MenuClearCore
import SwiftUI

/// Visual Drag-and-Drop Menu Bar Layout & Sort Workbench.
/// Lets users drag icons freely across Visible (Top Bar), Hidden (Fixed Drawer), and Always Hidden zones,
/// and reorder items left-to-right with zero manual ⌘+Drag wrestling.
struct LayoutEditorView: View {
    let coordinator: MenuClearCoordinator
    @State private var targetedZone: MenuBarZone?
    @State private var targetedItemID: String?

    private var visibleItems: [MenuBarItemDescriptor] {
        coordinator.discoveredItems.filter { $0.zone == .visible || $0.zone == .privacySafe }
    }

    private var hiddenItems: [MenuBarItemDescriptor] {
        coordinator.discoveredItems.filter { $0.zone == .hidden }
    }

    private var alwaysHiddenItems: [MenuBarItemDescriptor] {
        coordinator.discoveredItems.filter { $0.zone == .alwaysHidden }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Top helper & sync status bar
            HStack(spacing: 10) {
                Image(systemName: coordinator.isSyncingLayout ? "arrow.trianglehead.2.clockwise" : "hand.draw")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(BrandTheme.glacialAccent)
                Text(coordinator.isSyncingLayout
                     ? String(localized: "layout.syncing")
                     : String(localized: "layout.hint"))
                    .font(.system(size: 12))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button(String(localized: "bar.catalog.refresh")) {
                    coordinator.refreshCatalog()
                }
                .buttonStyle(.bordered)
                .tint(.primary)
                .controlSize(.small)
            }
            .padding(12)
            .background(BrandTheme.glacialSoft, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(BrandTheme.glacialBorder, lineWidth: 0.75)
            )

            if !coordinator.hasAccessibilityPermission {
                TitaniumGroupCard {
                    HStack(spacing: 12) {
                        Image(systemName: "hand.raised.circle.fill")
                            .font(.system(size: 24))
                            .foregroundStyle(BrandTheme.glacialAccent)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(String(localized: "layout.ax.title"))
                                .font(.system(size: 13.5, weight: .semibold))
                            Text(String(localized: "layout.ax.desc"))
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        HStack(spacing: 8) {
                            Button(String(localized: "advanced.tier1.reset")) {
                                coordinator.resetStaleAccessibilityAndReauthorize()
                            }
                            .buttonStyle(.bordered)
                            .tint(.primary)
                            .controlSize(.small)

                            Button(String(localized: "advanced.tier1.grant")) {
                                coordinator.requestAccessibilityAccess()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(BrandTheme.glacialAccent)
                            .controlSize(.small)
                        }
                    }
                    .padding(16)
                }
            } else {
                // Zone 1: Visible (Top Menu Bar)
                zoneTray(
                    zone: .visible,
                    title: String(localized: "layout.zone.visible.title"),
                    subtitle: String(localized: "layout.zone.visible.desc"),
                    symbol: "menubar.rectangle",
                    accent: BrandTheme.glacialAccent,
                    items: visibleItems
                )

                // Zone 2: Hidden (Fixed Button Drawer)
                zoneTray(
                    zone: .hidden,
                    title: String(localized: "layout.zone.hidden.title"),
                    subtitle: String(localized: "layout.zone.hidden.desc"),
                    symbol: "square.grid.2x2",
                    accent: BrandTheme.glacialAccent,
                    items: hiddenItems
                )

                // Zone 3: Always Hidden
                zoneTray(
                    zone: .alwaysHidden,
                    title: String(localized: "layout.zone.always.title"),
                    subtitle: String(localized: "layout.zone.always.desc"),
                    symbol: "eye.slash",
                    accent: BrandTheme.cautionAmber,
                    items: alwaysHiddenItems
                )
            }
        }
        .onAppear {
            coordinator.refreshCatalog()
        }
    }

    @ViewBuilder
    private func zoneTray(
        zone: MenuBarZone,
        title: String,
        subtitle: String,
        symbol: String,
        accent: Color,
        items: [MenuBarItemDescriptor]
    ) -> some View {
        let isDropTargeted = targetedZone == zone

        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(accent)
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                Text("\(items.count)")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(accent.opacity(0.14), in: Capsule())
                Spacer()
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            if items.isEmpty {
                HStack {
                    Spacer()
                    Text(String(localized: "layout.drop.empty"))
                        .font(.system(size: 12))
                        .foregroundStyle(.tertiary)
                    Spacer()
                }
                .padding(.vertical, 18)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                        .foregroundStyle(isDropTargeted ? accent : BrandTheme.subtleBorder)
                )
            } else {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 136, maximum: 190), spacing: 8)],
                    alignment: .leading,
                    spacing: 8
                ) {
                    ForEach(items) { item in
                        LayoutItemChip(
                            coordinator: coordinator,
                            item: item,
                            isDropTargeted: targetedItemID == item.id,
                            onDropBefore: { draggedID in
                                guard draggedID != item.id else { return false }
                                coordinator.moveItemInLayout(
                                    itemID: draggedID,
                                    toZone: zone,
                                    beforeItemID: item.id
                                )
                                return true
                            },
                            onTargetChanged: { targeted in
                                targetedItemID = targeted ? item.id : (targetedItemID == item.id ? nil : targetedItemID)
                            }
                        )
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isDropTargeted ? accent.opacity(0.08) : BrandTheme.cardFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isDropTargeted ? accent : BrandTheme.subtleBorder, lineWidth: isDropTargeted ? 1.5 : 0.75)
        )
        .dropDestination(for: String.self) { droppedIDs, _ in
            guard let draggedID = droppedIDs.first else { return false }
            coordinator.moveItemInLayout(itemID: draggedID, toZone: zone, beforeItemID: nil)
            return true
        } isTargeted: { targeted in
            targetedZone = targeted ? zone : (targetedZone == zone ? nil : targetedZone)
        }
    }
}

private struct LayoutItemChip: View {
    let coordinator: MenuClearCoordinator
    let item: MenuBarItemDescriptor
    let isDropTargeted: Bool
    let onDropBefore: (String) -> Bool
    let onTargetChanged: (Bool) -> Void

    @State private var isHovered = false

    private var isPinned: Bool {
        LayoutOrderingEngine.isSystemPinned(item)
    }

    var body: some View {
        HStack(spacing: 7) {
            Image(nsImage: coordinator.catalogEngine.icon(for: item))
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 18, height: 18)

            Text(item.appName)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 2)

            if isPinned {
                Image(systemName: "lock.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            } else if isHovered {
                HStack(spacing: 3) {
                    miniBtn("chevron.left") {
                        coordinator.nudgeItemInLayout(itemID: item.id, delta: -1)
                    }
                    miniBtn("chevron.right") {
                        coordinator.nudgeItemInLayout(itemID: item.id, delta: 1)
                    }
                    miniBtn(item.zone == .visible ? "eye.slash" : "eye") {
                        coordinator.moveItemInLayout(
                            itemID: item.id,
                            toZone: item.zone == .visible ? .hidden : .visible,
                            beforeItemID: nil
                        )
                    }
                }
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(isDropTargeted ? BrandTheme.glacialSoft : Color(nsColor: .controlBackgroundColor).opacity(0.72))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(isDropTargeted ? BrandTheme.glacialAccent : BrandTheme.subtleBorder, lineWidth: isDropTargeted ? 1.5 : 0.75)
        )
        .onHover { hovering in
            isHovered = hovering
        }
        .modifier(DraggableIfMovable(itemID: item.id, isPinned: isPinned))
        .dropDestination(for: String.self) { droppedIDs, _ in
            guard let draggedID = droppedIDs.first else { return false }
            return onDropBefore(draggedID)
        } isTargeted: { targeted in
            onTargetChanged(targeted)
        }
        .help(item.displaySubtitle.isEmpty ? item.appName : "\(item.appName) · \(item.displaySubtitle)")
    }

    private func miniBtn(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 17, height: 17)
                .background(BrandTheme.cardFill, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct DraggableIfMovable: ViewModifier {
    let itemID: String
    let isPinned: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if isPinned {
            content
        } else {
            content.draggable(itemID)
        }
    }
}
