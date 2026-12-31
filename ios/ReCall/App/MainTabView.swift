import SwiftUI
import UIKit

/// App scaffold: a tan tab bar (Reminders ↔ Actions ↔ Calendar ↔ PRO) with a centered, raised crimson FAB. The FAB
/// is a lightning bolt; press it to "charge" (haptic) and the three entry types fan out — Reminder
/// (left), Action (up), Event (right). Drag onto one and release to pick, or tap one.
struct MainTabView: View {
    @ObservedObject private var titleEditing = CardTitleEditingState.shared
    @EnvironmentObject var store: ReminderStore
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var tab: Tab = .reminders
    @StateObject private var proImages = ProImageStore()
    private struct EntryPresentation: Identifiable {
        let id = UUID()
        let kind: ReminderKind
        let existing: Reminder?
    }
    @State private var entryForm: EntryPresentation?
    @State private var fabMenuOpen = false
    @State private var highlighted: ReminderKind?
    @State private var draggingFab = false
    @State private var menuWasOpenAtStart = false

    private let impactGen = UIImpactFeedbackGenerator(style: .heavy)
    private let selectionGen = UISelectionFeedbackGenerator()

    enum Tab: CaseIterable { case reminders, actions, calendar, pro }

    var body: some View {
        ZStack(alignment: .bottom) {
            Brand.tan.ignoresSafeArea()
            ScrollViewReader { proxy in
                content
                    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                        guard titleEditing.isEditing else { return }
                        withAnimation(.easeOut(duration: 0.2)) {
                            proxy.scrollTo("activeCardTitleEditor", anchor: .center)
                        }
                    }
            }
            if fabMenuOpen {
                Color.black.opacity(0.45).ignoresSafeArea()
                    .onTapGesture { closeFabMenu() }
                    .transition(.opacity)
            }
            if !titleEditing.isEditing { tabBar }
        }
        .preferredColorScheme(.dark)
        .sheet(item: $entryForm) { presentation in
            entrySheetContent(for: presentation)
        }
    }

    @ViewBuilder private func entrySheetContent(for presentation: EntryPresentation) -> some View {
        let form = ReminderFormView(
            initialKind: presentation.kind,
            existing: presentation.existing,
            existingTags: knownTags
        ) { store.save($0) }
        if #available(iOS 18.0, *) {
            form.presentationSizing(.page)
        } else {
            form
        }
    }

    @ViewBuilder private var content: some View {
        if #available(iOS 26.0, *) {
            // Keep the navy header solid behind the status bar instead of fading to the tan body.
            tabContent.scrollEdgeEffectHidden(true, for: .top)
        } else {
            tabContent
        }
    }

    @ViewBuilder private var tabContent: some View {
        switch tab {
        case .reminders:
            RemindersHomeView(onOpen: { open($0) })
        case .actions:
            ActionsHomeView(onOpen: { open($0) })
        case .calendar:
            CalendarView(onOpen: { open($0) })
        case .pro:
            ProLibraryView(library: proImages, onPick: { pickShape($0) })
        }
    }

    // MARK: - Tab bar + centered FAB

    private var tabBar: some View {
        HStack(spacing: 0) {
            tabButton(.reminders, icon: "clock", label: "Reminders").frame(maxWidth: .infinity)
            tabButton(.actions, icon: "bolt", label: "Actions").frame(maxWidth: .infinity)
            Color.clear.frame(width: 76, height: 1)         // gap for the centered FAB
            tabButton(.calendar, icon: "calendar", label: "Calendar").frame(maxWidth: .infinity)
            tabButton(.pro, icon: "briefcase.fill", label: "PRO").frame(maxWidth: .infinity)
        }
        .frame(maxWidth: horizontalSizeClass == .regular ? 680 : .infinity)
        .padding(.top, 10)
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity)
        .background(Color.white)
        .background(Color.white.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            Rectangle().fill(Color.black.opacity(0.08)).frame(height: 0.5)
                .ignoresSafeArea(.container, edges: .horizontal)
        }
        .overlay(alignment: .top) {
            ZStack {
                if fabMenuOpen {
                    fabOption(.reminder, icon: "clock").offset(x: -76, y: -40)
                    fabOption(.action, icon: "bolt.fill").offset(x: 0, y: -116)
                    fabOption(.event, icon: "calendar").offset(x: 76, y: -40)
                }
                fab.offset(y: -22)
            }
        }
    }

    private func tabButton(_ t: Tab, icon: String, label: String) -> some View {
        let active = tab == t
        return Button { tab = t } label: {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 22, weight: .bold))
                Text(label).font(.system(size: 13, weight: .heavy))
            }
            .foregroundStyle(Brand.nearBlack.opacity(active ? 1 : 0.45))
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }

    private var fab: some View {
        borderedSymbol(fabMenuOpen ? "xmark" : "bolt.fill")
            .frame(width: 64, height: 64)
            .background(Brand.crimson)
            .clipShape(Circle())
            .shadow(color: .black.opacity(0.3), radius: 12, y: 6)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        if !draggingFab {
                            draggingFab = true
                            menuWasOpenAtStart = fabMenuOpen
                            impactGen.prepare(); selectionGen.prepare()
                            if !fabMenuOpen {
                                impactGen.impactOccurred()
                                withAnimation(.spring(response: 0.34, dampingFraction: 0.72)) { fabMenuOpen = true }
                            }
                        }
                        let target = targetKind(for: value.translation)
                        if target != highlighted {
                            highlighted = target
                            if target != nil { selectionGen.selectionChanged() }
                        }
                    }
                    .onEnded { _ in
                        if let k = highlighted {
                            impactGen.impactOccurred()
                            startEntry(k)
                        } else if menuWasOpenAtStart {
                            closeFabMenu()
                        }
                        draggingFab = false
                        highlighted = nil
                    }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(fabMenuOpen ? "Close menu" : "New entry")
            .accessibilityIdentifier("chargeFab")
            .accessibilityAddTraits(.isButton)
    }

    /// White SF Symbol with a thin black outline (black copy slightly larger, behind the white).
    private func borderedSymbol(_ name: String) -> some View {
        ZStack {
            Image(systemName: name).font(.system(size: 30, weight: .bold)).foregroundStyle(.black)
            Image(systemName: name).font(.system(size: 25, weight: .bold)).foregroundStyle(.white)
        }
    }

    private func fabOption(_ kind: ReminderKind, icon: String) -> some View {
        let active = highlighted == kind
        return Button { startEntry(kind) } label: {
            VStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 20, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(active ? Brand.crimson : Brand.nearBlack, in: Circle())
                    .overlay(Circle().stroke(Color.white.opacity(active ? 0.9 : 0.15), lineWidth: 1.5))
                    .scaleEffect(active ? 1.15 : 1)
                Text(kind.label).font(.system(size: 12, weight: .heavy)).foregroundStyle(Brand.crimson)
            }
            .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
    }

    /// Maps a drag offset from the FAB to a fanned option: left = reminder, up = action, right = event.
    private func targetKind(for t: CGSize) -> ReminderKind? {
        guard hypot(t.width, t.height) > 30 else { return nil }
        let a = atan2(-t.height, t.width) * 180 / .pi      // up = +90, right = 0, left = ±180
        if a >= 45 && a < 135 { return .action }
        if a >= -45 && a < 45 { return .event }
        if a >= 135 || a < -135 { return .reminder }
        return nil
    }

    // MARK: - Actions

    /// Tags the user has used before, most-used first — offered as quick picks in the entry form.
    private var knownTags: [String] {
        let counts = Dictionary(store.reminders.flatMap { $0.tags }.map { ($0, 1) }, uniquingKeysWith: +)
        return counts.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.map(\.key)
    }

    private func closeFabMenu() {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { fabMenuOpen = false }
    }
    private func startEntry(_ kind: ReminderKind) {
        closeFabMenu()
        entryForm = EntryPresentation(kind: kind, existing: nil)
    }
    private func pickShape(_ shape: ShapeTileSpec) {
        var draft = Reminder()
        draft.kind = .reminder
        draft.title = CardTitleStore.shared.title(for: shape.cardTitle)
        draft.seededFromTemplateID = shape.templateID
        entryForm = EntryPresentation(kind: .reminder, existing: draft)
    }
    private func open(_ r: Reminder) {
        entryForm = EntryPresentation(kind: r.kind, existing: r)
    }
}

/// Professional template library. The layout intentionally behaves like a masonry/waterfall board:
/// uneven cards remain their natural heights and flow through two independent columns.
struct ProfessionalTemplatesView: View {
    var onPick: (ShapeTileSpec) -> Void = { _ in }
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var isRegularWidth: Bool { horizontalSizeClass == .regular }

    private let starterLeftTiles: [ShapeTileSpec] = [
        .init(id: "pro-reply", title: "Reply with leverage", bg: Brand.crimson, fg: .white, tags: ["PERSON", "URL"], height: 170, dark: true, templateID: "FindLeveragePointReminder"),
        .init(id: "pro-note", title: "Turn note into ask", bg: Brand.primaryYellow, fg: .black, tags: ["ACTION"], height: 145, dark: false),
    ]

    private let starterRightTiles: [ShapeTileSpec] = [
        .init(id: "pro-meeting", title: "Before the meeting", bg: Brand.primaryBlue, fg: .white, tags: ["TIME", "NOTES"], height: 210, dark: true, templateID: "ScanCalendarReminder"),
    ]

    private let proLeftTiles: [ShapeTileSpec] = [
        .init(id: "pro-research", title: "Research sprint", bg: Brand.nearBlack, fg: .white, tags: ["URL", "TIME", "PRO"], height: 140, dark: true),
        .init(id: "pro-client", title: "Client follow-up", bg: Brand.primaryGreen, fg: .white, tags: ["PERSON", "DATE"], height: 155, dark: true),
        .init(id: "pro-decision", title: "Decision receipt", bg: Brand.tan, fg: Brand.nearBlack, tags: ["PROOF"], height: 175, dark: false),
    ]

    private let proRightTiles: [ShapeTileSpec] = [
        .init(id: "pro-promise", title: "Promise tracker", bg: Brand.darkRed, fg: .white, tags: ["PERSON", "TIME"], height: 140, dark: true),
        .init(id: "pro-reset", title: "Professional reset", bg: Brand.tileBlue, fg: .white, tags: ["CUE"], height: 150, dark: true),
        .init(id: "pro-send", title: "Send the clean version", bg: Brand.tileGray, fg: Brand.nearBlack, tags: ["DELEGATE"], height: 190, dark: false),
    ]

    var body: some View {
        ScrollView {
            templateBand
        }
        .background(Brand.tan)
        .accessibilityIdentifier("professionalTemplatesHome")
    }

    private var templateBand: some View {
        VStack(alignment: .leading, spacing: 18) {
            masonryColumns(left: starterLeftTiles, right: starterRightTiles)
            VStack(spacing: 0) {
                masonryColumns(left: proLeftTiles, right: proRightTiles)
            }
            .accessibilityElement(children: .contain)
                .accessibilityIdentifier("professionalTemplateGrid")
        }
        .padding(.top, isRegularWidth ? 24 : 18)
        .padding(.horizontal, isRegularWidth ? 28 : 16)
        .padding(.bottom, 150)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Brand.tan)
    }

    private func masonryColumns(left: [ShapeTileSpec], right: [ShapeTileSpec]) -> some View {
        HStack(alignment: .top, spacing: isRegularWidth ? 16 : 10) {
            column(left)
            column(right)
        }
    }

    private func column(_ tiles: [ShapeTileSpec]) -> some View {
        VStack(spacing: isRegularWidth ? 16 : 10) {
            ForEach(tiles) { spec in
                EditableCardButton(cardTitle: spec.cardTitle, action: { onPick(spec) }) {
                    ShapeTile(spec: spec)
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("shapeCard-\(spec.id)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }
}
