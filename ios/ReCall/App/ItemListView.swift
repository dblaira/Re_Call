import SwiftUI
import UIKit

/// A light-themed list of items of one kind: active rows on top, then completed greyed at the
/// bottom. Each row swipes right to reveal Done/Reopen + Delete. Used by the Reminders and
/// Actions tabs, both of which sit on a white page.
struct ItemListView: View {
    @EnvironmentObject var store: ReminderStore
    let kind: ReminderKind
    var onOpen: (Reminder) -> Void

    var body: some View {
        let active = store.active.filter { $0.kind == kind }
        let done = store.completed.filter { $0.kind == kind }
        VStack(alignment: .leading, spacing: 10) {
            if active.isEmpty && done.isEmpty {
                Text("Nothing here yet — tap + to add one.")
                    .font(.system(size: 15)).foregroundStyle(.black.opacity(0.4))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
            }
            ForEach(active) { r in
                ItemRow(reminder: r,
                        onToggle: { store.complete(r) },
                        onTap: { onOpen(r) },
                        onDelete: { store.delete(r) })
            }
            if !done.isEmpty {
                Text("Completed")
                    .font(.system(size: 13, weight: .heavy)).textCase(.uppercase)
                    .foregroundStyle(.black.opacity(0.35))
                    .padding(.top, 10)
                ForEach(done) { r in
                    ItemRow(reminder: r, completed: true,
                            onToggle: { store.uncomplete(r) },
                            onTap: { onOpen(r) },
                            onDelete: { store.delete(r) })
                }
            }
        }
    }
}

/// SAVY's collapsed completed indicator — `SavyReminderScreens.completedBottomSection`.
/// Closed: `COMPLETED 5 >`. Open: the existing `ItemRow` list.
struct CompletedBand: View {
    let items: [Reminder]
    var toggleIdentifier: String
    var onOpen: (Reminder) -> Void
    var onUncomplete: (Reminder) -> Void
    var onDelete: (Reminder) -> Void
    var bottomPadding: CGFloat = 4

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var isExpanded = false

    private var isRegularWidth: Bool { horizontalSizeClass == .regular }

    var body: some View {
        if items.isEmpty {
            EmptyView()
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    UISelectionFeedbackGenerator().selectionChanged()
                    withAnimation(.snappy) { isExpanded.toggle() }
                } label: {
                    HStack(spacing: 8) {
                        Text("Completed")
                            .font(.system(size: 13, weight: .heavy))
                            .textCase(.uppercase)
                            .tracking(1.5)
                            .foregroundStyle(Brand.nearBlack)
                        Text("\(items.count)")
                            .font(.system(size: 12, weight: .heavy))
                            .foregroundStyle(Brand.crimson)
                        Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 11, weight: .heavy))
                            .foregroundStyle(Brand.crimson)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isExpanded ? "Hide completed items" : "Show completed items")
                .accessibilityIdentifier(toggleIdentifier)

                if isExpanded {
                    if isRegularWidth {
                        LazyVGrid(
                            columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)],
                            alignment: .leading,
                            spacing: 10
                        ) {
                            ForEach(items.prefix(12)) { reminder in
                                ItemRow(
                                    reminder: reminder,
                                    completed: true,
                                    darkBackground: false,
                                    onToggle: { onUncomplete(reminder) },
                                    onTap: { onOpen(reminder) },
                                    onDelete: { onDelete(reminder) }
                                )
                            }
                        }
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    } else {
                        ForEach(items.prefix(12)) { reminder in
                            ItemRow(
                                reminder: reminder,
                                completed: true,
                                darkBackground: false,
                                onToggle: { onUncomplete(reminder) },
                                onTap: { onOpen(reminder) },
                                onDelete: { onDelete(reminder) }
                            )
                        }
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
            }
            .padding(.top, 18)
            .padding(.horizontal, isRegularWidth ? 28 : 16)
            .padding(.bottom, bottomPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Brand.tan)
        }
    }
}

/// One item row on a white page. Tap to open; tap the circle to complete/reopen. Swipe right to
/// reveal Done/Reopen + Delete.
struct ItemRow: View {
    let reminder: Reminder
    var completed: Bool = false
    var darkBackground: Bool = false
    var onToggle: () -> Void
    var onTap: () -> Void
    var onDelete: (() -> Void)? = nil

    @StateObject private var titleSession = CardTitleSession()
    @State private var offset: CGFloat = 0
    private let actionsWidth: CGFloat = 132
    private var ink: Color { darkBackground ? Brand.tan : .black }

    var body: some View {
        ZStack(alignment: .leading) {
            if offset > 0 { actions }
            Group {
                if titleSession.isEditing { rowContent }
                else {
                    rowContent
                        .simultaneousGesture(swipe)
                        .onTapGesture {
                            if offset != 0 { withAnimation(.snappy) { offset = 0 } }
                            else { onTap() }
                        }
                        .recallCardTitleHold(.reminder(reminder), session: titleSession)
                }
            }
            .background(darkBackground ? Color.white.opacity(0.04) : (completed ? Color.black.opacity(0.03) : Color.white))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.black.opacity(0.08)))
            .offset(x: offset)
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .opacity(completed && !titleSession.isEditing ? 0.7 : 1)
        .recallCardTitleContext(titleSession)
        .onChange(of: titleSession.isEditing) { _, editing in if editing { offset = 0 } }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("itemCard-\(reminder.id.uuidString)")
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 16)
            .onChanged { v in
                guard abs(v.translation.width) > abs(v.translation.height) else { return }
                offset = min(max(v.translation.width, 0), actionsWidth)
            }
            .onEnded { _ in
                withAnimation(.snappy) { offset = offset > actionsWidth / 2 ? actionsWidth : 0 }
            }
    }

    private var actions: some View {
        HStack(spacing: 0) {
            swipeButton(completed ? "Reopen" : "Done",
                        icon: completed ? "arrow.uturn.left" : "checkmark",
                        bg: Brand.tan, foreground: Brand.nearBlack) {
                withAnimation(.snappy) { offset = 0 }
                onToggle()
            }
            swipeButton("Delete", icon: "trash", bg: Color(hex: 0xB00124)) {
                withAnimation(.snappy) { offset = 0 }
                onDelete?()
            }
        }
        .frame(width: actionsWidth)
        .frame(maxHeight: .infinity)
    }

    private func swipeButton(_ title: String, icon: String, bg: Color, foreground: Color = .white, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(foreground)
                .frame(width: actionsWidth / 2)
                .frame(maxHeight: .infinity)
                .background(bg)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private var rowContent: some View {
        HStack(spacing: 12) {
            Button(action: onToggle) {
                Image(systemName: completed ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 24))
                    .foregroundStyle(completed ? Brand.crimson : Color.black.opacity(0.3))
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 3) {
                CardTitleText(card: .reminder(reminder))
                    .tint(ink)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(ink.opacity(completed && !titleSession.isEditing ? 0.65 : 1))
                    .strikethrough(completed && !titleSession.isEditing)
                    .lineLimit(2)
                if let sub = subtitle {
                    Text(sub).font(.system(size: 14)).foregroundStyle(ink.opacity(0.45)).lineLimit(1)
                }
            }

            Spacer(minLength: 8)
            if !completed { trailingMeta }
        }
        .padding(12)
        .contentShape(Rectangle())
    }

    @ViewBuilder private var trailingMeta: some View {
        VStack(alignment: .trailing, spacing: 4) {
            HStack(spacing: 5) {
                if reminder.flag {
                    Image(systemName: "flag.fill").font(.system(size: 12)).foregroundStyle(Brand.crimson)
                }
                if reminder.priority != .none {
                    Text(reminder.priority.marks).font(.system(size: 13, weight: .heavy)).foregroundStyle(Brand.crimson)
                }
            }
            if let when = reminder.whenLabel {
                Text(when).font(.system(size: 13, weight: .bold)).foregroundStyle(Brand.crimson)
            }
        }
    }

    private var subtitle: String? {
        if !reminder.notes.isEmpty { return reminder.notes }
        let extras = [
            reminder.listName == "Reminders" ? "" : reminder.listName,
            reminder.locationName,
            reminder.tags.map { "#\($0)" }.joined(separator: " "),
        ].filter { !$0.isEmpty }
        return extras.isEmpty ? nil : extras.joined(separator: " · ")
    }
}

// MARK: - Reusable swipe container

/// One revealed action behind a swiped row.
struct SwipeAction: Identifiable {
    let id = UUID()
    let title: String
    let icon: String
    let bg: Color
    var foreground: Color = .white
    let run: () -> Void
}

/// Wraps any row content and reveals leading action buttons on a right-swipe. Tap (when closed)
/// fires `onTap`; tap (when open) closes. Works inside a ScrollView.
///
/// Home Up Next reorder lives in `UpNextCardRow` (UIKit gestures). Do not add per-row SwiftUI
/// drag/long-press reorder here — it froze home scroll on device (HANDOFF §5b).
struct SwipeRow<Content: View>: View {
    let cardTitle: CardTitle
    let actions: [SwipeAction]
    var onTap: () -> Void = {}
    var cornerRadius: CGFloat = 12
    var swipeEnabled: Bool = true
    @ViewBuilder var content: Content

    @StateObject private var titleSession = CardTitleSession()
    @State private var offset: CGFloat = 0
    private var actionsWidth: CGFloat { CGFloat(actions.count) * 64 }

    var body: some View {
        interactiveContent
            .background(alignment: .leading) {
                if offset > 0 { actionTray }
            }
            .recallCardTitleContext(titleSession)
            .onChange(of: titleSession.isEditing) { _, editing in if editing { offset = 0 } }
            .zIndex(titleSession.isEditing ? 1 : 0)
    }

    private var actionTray: some View {
        HStack(spacing: 0) {
            ForEach(actions) { a in
                Button {
                    withAnimation(.snappy) { offset = 0 }
                    a.run()
                } label: {
                    Image(systemName: a.icon)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(a.foreground)
                        .frame(width: 64)
                        .frame(maxHeight: .infinity)
                        .background(a.bg)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(a.title)
            }
        }
        .frame(width: actionsWidth)
        .frame(maxHeight: .infinity)
    }

    @ViewBuilder private var interactiveContent: some View {
        if titleSession.isEditing { content }
        else {
            content
                .offset(x: offset)
                .onTapGesture {
                    if offset != 0 { withAnimation(.snappy) { offset = 0 } }
                    else { onTap() }
                }
                .simultaneousGesture(swipeDragGesture)
                .recallCardTitleHold(cardTitle, session: titleSession)
        }
    }

    /// Horizontal swipe — simultaneous so vertical pans reach the ScrollView.
    private var swipeDragGesture: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { v in
                guard swipeEnabled else { return }
                guard abs(v.translation.width) > abs(v.translation.height) else { return }
                offset = min(max(v.translation.width, 0), actionsWidth)
            }
            .onEnded { _ in
                guard swipeEnabled else { return }
                withAnimation(.snappy) { offset = offset > actionsWidth / 2 ? actionsWidth : 0 }
            }
    }

}
