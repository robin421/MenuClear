import AppKit
import MenuClearCore
import SwiftUI

/// Silky-Smooth Draft Drag-and-Drop Menu Bar Layout & Sort Workbench.
/// All drags stage purely in local memory (zero cursor hijacking / zero stutter);
/// changes commit cleanly in one minimal batch when the user clicks "Apply Changes".
struct LayoutEditorView: View {
    let coordinator: MenuClearCoordinator
    @State private var targetedZone: MenuBarZone?
    @State private var targetedItemID: String?

    private var changedIDs: Set<String> {
        coordinator.pendingChangedItemIDs
    }

    private var visibleItems: [MenuBarItemDescriptor] {
        let movable = coordinator.draftItems.filter { $0.zone == .visible }
        let pinned = coordinator.draftItems.filter { $0.zone == .privacySafe }
        return movable + pinned
    }

    private var hiddenItems: [MenuBarItemDescriptor] {
        coordinator.draftItems.filter { $0.zone == .hidden }
    }

    private var alwaysHiddenItems: [MenuBarItemDescriptor] {
        coordinator.draftItems.filter { $0.zone == .alwaysHidden }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Top helper & refresh bar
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
                .disabled(coordinator.isSyncingLayout)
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
        .opacity(coordinator.isSyncingLayout ? 0.72 : 1.0)
        .allowsHitTesting(!coordinator.isSyncingLayout)
        .onAppear {
            if !coordinator.hasPendingLayoutChanges {
                coordinator.refreshCatalog()
            }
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
                        .foregroundStyle(isDropTargeted ? accent : .secondary.opacity(0.65))
                    Spacer()
                }
                .padding(.vertical, 20)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(style: StrokeStyle(lineWidth: isDropTargeted ? 1.5 : 1, dash: [5, 4]))
                        .foregroundStyle(isDropTargeted ? accent : BrandTheme.subtleBorder)
                )
            } else {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 142, maximum: 196), spacing: 8)],
                    alignment: .leading,
                    spacing: 8
                ) {
                    ForEach(items) { item in
                        LayoutItemChip(
                            coordinator: coordinator,
                            item: item,
                            isDropTargeted: targetedItemID == item.id,
                            isPendingChange: changedIDs.contains(item.id),
                            onDropBefore: { draggedID in
                                guard draggedID != item.id else { return false }
                                targetedItemID = nil
                                targetedZone = nil
                                withAnimation(.snappy(duration: 0.22)) {
                                    coordinator.stageMoveItemInDraft(
                                        itemID: draggedID,
                                        toZone: zone,
                                        beforeItemID: item.id
                                    )
                                }
                                return true
                            },
                            onTargetChanged: { targeted in
                                targetedItemID = targeted ? item.id : (targetedItemID == item.id ? nil : targetedItemID)
                            },
                            onStageMoveToZone: { targetZone in
                                withAnimation(.snappy(duration: 0.22)) {
                                    coordinator.stageMoveItemInDraft(
                                        itemID: item.id,
                                        toZone: targetZone,
                                        beforeItemID: nil
                                    )
                                }
                            }
                        )
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isDropTargeted ? accent.opacity(0.09) : BrandTheme.cardFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(isDropTargeted ? accent : BrandTheme.subtleBorder, lineWidth: isDropTargeted ? 1.6 : 0.75)
        )
        .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .dropDestination(for: String.self) { droppedIDs, _ in
            guard let draggedID = droppedIDs.first else { return false }
            targetedZone = nil
            targetedItemID = nil
            withAnimation(.snappy(duration: 0.22)) {
                coordinator.stageMoveItemInDraft(itemID: draggedID, toZone: zone, beforeItemID: nil)
            }
            return true
        } isTargeted: { targeted in
            targetedZone = targeted ? zone : (targetedZone == zone ? nil : targetedZone)
        }
    }
}

/// Sticky bottom Commit Bar pinned below ScrollView in the Layout tab so Discard & Apply are always 1 click away.
struct LayoutCommitFooterBar: View {
    let coordinator: MenuClearCoordinator

    private var pendingCount: Int {
        coordinator.pendingChangedItemIDs.count
    }

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 12) {
                if coordinator.isSyncingLayout {
                    ProgressView()
                        .controlSize(.small)
                    Text(syncStatusText)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(BrandTheme.glacialAccent)
                } else if pendingCount > 0 {
                    Circle()
                        .fill(BrandTheme.glacialAccent)
                        .frame(width: 8, height: 8)
                    Text(String(format: String(localized: "layout.footer.pending"), Int64(pendingCount)))
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.primary)
                } else {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(BrandTheme.privacyGreen)
                    Text(String(localized: "layout.footer.clean"))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button(String(localized: "layout.discard")) {
                    withAnimation(.snappy(duration: 0.2)) {
                        coordinator.discardLayoutDraft()
                    }
                }
                .buttonStyle(.bordered)
                .tint(.primary)
                .controlSize(.regular)
                .disabled(pendingCount == 0 || coordinator.isSyncingLayout)

                Button(String(localized: "layout.apply")) {
                    coordinator.commitLayoutDraft()
                }
                .buttonStyle(.borderedProminent)
                .tint(BrandTheme.glacialAccent)
                .controlSize(.regular)
                .disabled(pendingCount == 0 || coordinator.isSyncingLayout)
                .keyboardShortcut(.return, modifiers: .command)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial)
        }
    }

    private var syncStatusText: String {
        if coordinator.layoutSyncTotal > 0 {
            return String(
                format: String(localized: "layout.footer.syncing"),
                Int64(coordinator.layoutSyncCompleted),
                Int64(coordinator.layoutSyncTotal)
            )
        }
        return String(localized: "layout.syncing")
    }
}

private struct LayoutItemChip: View {
    let coordinator: MenuClearCoordinator
    let item: MenuBarItemDescriptor
    let isDropTargeted: Bool
    let isPendingChange: Bool
    let onDropBefore: (String) -> Bool
    let onTargetChanged: (Bool) -> Void
    let onStageMoveToZone: (MenuBarZone) -> Void

    @State private var isHovered = false

    private var isPinned: Bool {
        LayoutOrderingEngine.isSystemPinned(item)
    }

    var body: some View {
        let chipContent = HStack(spacing: 7) {
            Image(nsImage: coordinator.catalogEngine.icon(for: item))
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 18, height: 18)

            Text(item.displayName)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 2)

            if isPendingChange {
                Circle()
                    .fill(BrandTheme.glacialAccent)
                    .frame(width: 6, height: 6)
            }

            if isPinned {
                Image(systemName: "lock.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            } else {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(isHovered ? .secondary : .tertiary)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(chipFillColor)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(chipBorderColor, lineWidth: isDropTargeted ? 1.5 : (isPendingChange ? 1.1 : 0.75))
        )
        .overlay(alignment: .leading) {
            if isDropTargeted {
                Capsule()
                    .fill(BrandTheme.glacialAccent)
                    .frame(width: 3, height: 22)
                    .offset(x: -5)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

        chipContent
            .onHover { hovering in
                isHovered = hovering
            }
            .modifier(DraggableChipModifier(itemID: item.id, isPinned: isPinned, preview: {
                HStack(spacing: 6) {
                    Image(nsImage: coordinator.catalogEngine.icon(for: item))
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 16, height: 16)
                    Text(item.displayName)
                        .font(.system(size: 12, weight: .semibold))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(BrandTheme.glacialAccent.opacity(0.6), lineWidth: 1)
                )
            }))
            .dropDestination(for: String.self) { droppedIDs, _ in
                guard let draggedID = droppedIDs.first else { return false }
                return onDropBefore(draggedID)
            } isTargeted: { targeted in
                onTargetChanged(targeted)
            }
            .contextMenu {
                if !isPinned {
                    if item.zone != .visible {
                        Button(String(localized: "layout.ctx.visible")) {
                            onStageMoveToZone(.visible)
                        }
                    }
                    if item.zone != .hidden {
                        Button(String(localized: "layout.ctx.hidden")) {
                            onStageMoveToZone(.hidden)
                        }
                    }
                    if item.zone != .alwaysHidden {
                        Button(String(localized: "layout.ctx.always")) {
                            onStageMoveToZone(.alwaysHidden)
                        }
                    }
                }
            }
            .help(item.displaySubtitle.isEmpty ? item.appName : "\(item.appName) · \(item.displaySubtitle)")
    }

    private var chipFillColor: Color {
        if isDropTargeted {
            return BrandTheme.glacialSoft
        }
        if isPendingChange {
            return BrandTheme.glacialSoft.opacity(0.65)
        }
        return Color(nsColor: .controlBackgroundColor).opacity(isHovered ? 0.92 : 0.72)
    }

    private var chipBorderColor: Color {
        if isDropTargeted {
            return BrandTheme.glacialAccent
        }
        if isPendingChange {
            return BrandTheme.glacialAccent.opacity(0.55)
        }
        return isHovered ? BrandTheme.subtleBorder.opacity(1.5) : BrandTheme.subtleBorder
    }
}

private struct DraggableChipModifier<Preview: View>: ViewModifier {
    let itemID: String
    let isPinned: Bool
    @ViewBuilder let preview: () -> Preview

    @ViewBuilder
    func body(content: Content) -> some View {
        if isPinned {
            content
        } else {
            content.draggable(itemID) {
                preview()
            }
        }
    }
}
