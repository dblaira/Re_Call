import SwiftUI

/// Dedicated Actions tab. Same editorial language as Reminders, but narrowed to things Adam can do.
struct ActionsHomeView: View {
    var onOpen: (Reminder) -> Void = { _ in }

    @EnvironmentObject private var store: ReminderStore
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var armedReorderId: UUID?

    private var isRegularWidth: Bool { horizontalSizeClass == .regular }

    private var actions: [Reminder] {
        store.active.filter { $0.kind == .action }
    }

    private var completedActions: [Reminder] {
        store.completed.filter { $0.kind == .action }
    }

    var body: some View {
        VStack(spacing: 0) {
            BrandPageHeader(title: "Actions") { EmptyView() }
            ScrollView {
                VStack(spacing: 0) {
                    priorityBand
                    completedBand
                }
            }
            .accessibilityIdentifier("actionsHome")
        }
        .background(Brand.tan)
    }

    private var priorityBand: some View {
        VStack(alignment: .leading, spacing: isRegularWidth ? 16 : 10) {
            if actions.isEmpty {
                emptyState
            } else if isRegularWidth {
                regularActionsGrid
            } else {
                ForEach(Array(actions.enumerated()), id: \.element.id) { idx, action in
                    actionCardRow(idx: idx, action: action, applyScale: true)
                }
            }
        }
        .padding(.top, isRegularWidth ? 20 : 14)
        .padding(.bottom, isRegularWidth ? 24 : 16)
        .padding(.horizontal, isRegularWidth ? 28 : 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Brand.tan)
    }

    @ViewBuilder private var regularActionsGrid: some View {
        let featured = Array(actions.prefix(2).enumerated())
        let rest = Array(actions.enumerated().dropFirst(2))

        if featured.count == 2 {
            HStack(alignment: .top, spacing: 16) {
                ForEach(featured, id: \.element.id) { idx, action in
                    actionCardRow(idx: idx, action: action, applyScale: false, minHeight: 168)
                        .frame(maxWidth: .infinity, alignment: .top)
                        .zIndex(armedReorderId == action.id ? 10 : 0)
                }
            }
        } else if let first = featured.first {
            actionCardRow(idx: first.offset, action: first.element, applyScale: false, minHeight: 168)
                .zIndex(armedReorderId == first.element.id ? 10 : 0)
        }

        if !rest.isEmpty {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 340), spacing: 16, alignment: .top)],
                alignment: .leading,
                spacing: 16
            ) {
                ForEach(rest, id: \.element.id) { idx, action in
                    actionCardRow(idx: idx, action: action, applyScale: false, minHeight: 136)
                        .zIndex(armedReorderId == action.id ? 10 : 0)
                }
            }
        }
    }

    private func actionCardRow(idx: Int, action: Reminder, applyScale: Bool, minHeight: CGFloat? = nil) -> some View {
        UpNextCardRow(
            reminderId: action.id,
            cardTitle: .reminder(action),
            armedId: $armedReorderId,
            actions: cardActions(action),
            onTap: { onOpen(action) },
            onMoveUp: { store.moveUpNext(action, direction: .up) },
            onMoveDown: { store.moveUpNext(action, direction: .down) }
        ) {
            BandCard(
                reminder: action,
                bg: cardColors(for: idx).bg,
                fg: cardColors(for: idx).fg,
                accent: cardColors(for: idx).accent,
                detail: idx == 0 ? .full : (idx == 1 ? .medium : .minimal),
                minHeight: minHeight,
                showsSubtleBorderOnTan: isRegularWidth
            )
            .scaleEffect(x: 1, y: applyScale ? cardScale(for: idx) : 1, anchor: .top)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(idx == 0 ? "topActionCard" : "actionCard")
        }
    }

    @ViewBuilder private var completedBand: some View {
        if completedActions.isEmpty {
            Brand.tan.frame(height: 150)
        } else {
            CompletedBand(
                items: completedActions,
                toggleIdentifier: "completedActionsToggle",
                onOpen: onOpen,
                onUncomplete: { store.uncomplete($0) },
                onDelete: { store.delete($0) },
                bottomPadding: 150
            )
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("No actions yet.")
                .font(Brand.serif(26))
                .foregroundStyle(.white)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Brand.nearBlack)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func cardActions(_ action: Reminder) -> [SwipeAction] {
        [
            SwipeAction(title: "Done", icon: "checkmark", bg: Brand.tan, foreground: Brand.nearBlack) { store.complete(action) },
            SwipeAction(title: action.pinned ? "Unpin" : "Pin", icon: "pin", bg: Brand.nearBlack) { store.togglePin(action) },
            SwipeAction(title: "Delete", icon: "trash", bg: Color(hex: 0xB00124)) { store.delete(action) },
        ]
    }

    private func cardColors(for index: Int) -> (bg: Color, fg: Color, accent: Color) {
        switch index {
        case 0: return (.white, Brand.nearBlack, Brand.crimson)
        case 1: return (Brand.darkRed, .white, .white)
        default: return (Brand.tan, Brand.nearBlack, Brand.crimson)
        }
    }

    private func cardScale(for index: Int) -> CGFloat {
        switch index {
        case 0: return 1.08
        case 1: return 1.02
        default: return 1
        }
    }
}
