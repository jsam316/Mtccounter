import SwiftUI

struct CounterView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var showingDetails = false
    @State private var showingSaveConfirm = false
    @State private var savedMessage: String?
    /// Asks the scroll view to bring the counters into view (after the
    /// service details close, or when the lock is turned on).
    @State private var scrollToCounters = 0

    private var locked: Bool { appState.countingLocked }
    /// The height the counter screen has, to fit the counters on it.
    @State private var screenHeight: CGFloat = 1000
    /// iPad (and other wide screens): everything is drawn larger.
    private var large: Bool { horizontalSizeClass == .regular }
    /// How big to draw the counters: an iPad in landscape (other than the
    /// 13-inch) is short, so the counters are tighter there to fit on screen.
    private var size: CounterSize {
        guard large else { return .phone }
        return screenHeight >= 900 ? .pad : .padShort
    }

    /// Id of the counting area: the total, both counters and Add Round.
    private static let countingArea = "countingArea"

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
            ScrollViewReader { proxy in
                ScrollView {
                    if large {
                        iPadContent(geo.size)
                    } else {
                        phoneContent
                    }
                }
                .onChange(of: scrollToCounters) { _ in
                    withAnimation(.easeInOut(duration: 0.35)) {
                        proxy.scrollTo(CounterView.countingArea, anchor: .center)
                    }
                }
            }
            .onAppear { screenHeight = geo.size.height }
            .onChange(of: geo.size.height) { screenHeight = $0 }
            }
            .toolbar(.hidden, for: .navigationBar)
            // While locked the tab bar is hidden, so only counting is possible.
            .toolbar(locked ? .hidden : .visible, for: .tabBar)
        }
        .onAppear {
            #if DEBUG
            if ScreenshotMode.showDetails { showingDetails = true }
            if ScreenshotMode.showSave { showingSaveConfirm = true }
            #endif
        }
        .sheet(isPresented: $showingDetails, onDismiss: {
            // Back from the details: show the counters, ready to count.
            scrollToCounters += 1
        }) {
            ServiceDetailsView()
        }
        .confirmationDialog(tr("Save this service?"), isPresented: $showingSaveConfirm, titleVisibility: .visible) {
            Button(tr("Save")) { save() }
            Button(tr("Edit service details")) {
                // Let this dialog finish closing before the sheet opens.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showingDetails = true }
            }
            Button(tr("Cancel"), role: .cancel) {}
        } message: {
            Text(saveSummary)
        }
        .alert(tr("Saved"), isPresented: Binding(get: { savedMessage != nil }, set: { if !$0 { savedMessage = nil } })) {
            Button(tr("OK"), role: .cancel) {}
        } message: {
            Text(savedMessage ?? "")
        }
    }

    /// What is about to be saved, shown before saving.
    private var saveSummary: String {
        var lines = [appState.details.shownRecap,
                     "\(tr("Total")) \(appState.grandTotal) (\(tr("Male")) \(appState.grandMale), \(tr("Female")) \(appState.grandFemale))"]
        if !appState.offertory.isEmpty {
            lines.append("\(tr("Offertory")) \(OffertoryMoney.plain(appState.offertory.totalMinor, appState.offertory.currencyInfo))")
        }
        return lines.joined(separator: "\n")
    }

    private func save() {
        guard !locked else { return }
        let summary = saveSummary
        appState.saveCurrentRecord()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        savedMessage = summary
    }

    private func toggleLock() {
        appState.countingLocked.toggle()
        if appState.countingLocked {
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            scrollToCounters += 1 // centre the counting area, as in the web app
        } else {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }

    // MARK: - Layout variants

    private var phoneContent: some View {
        VStack(spacing: 14) {
            headerView
            serviceDetailsCard
            countingArea
            if !appState.rounds.isEmpty {
                RoundsSectionView()
            }
        }
        .padding(.horizontal)
        .padding(.bottom)
    }

    /// iPad: larger controls, centred on the screen. Wide screens (landscape
    /// and the 13-inch models) put the rounds beside the counters; narrower
    /// ones (portrait mini, iPad, Air/Pro 11-inch) put them underneath.
    @ViewBuilder private func iPadContent(_ size: CGSize) -> some View {
        let sideBySide = size.width >= 1000 && !appState.rounds.isEmpty
        let gap: CGFloat = self.size == .padShort ? 12 : 20
        Group {
            if sideBySide {
                HStack(alignment: .top, spacing: 28) {
                    VStack(spacing: gap) { counterColumnContent }
                        .frame(maxWidth: .infinity)
                    RoundsSectionView(large: true)
                        .frame(width: min(400, size.width * 0.34))
                }
                .frame(maxWidth: 1180)
            } else {
                VStack(spacing: gap) {
                    counterColumnContent
                    if !appState.rounds.isEmpty {
                        RoundsSectionView(large: true)
                    }
                }
                .frame(maxWidth: 640)
            }
        }
        .padding(.horizontal, 32)
        .padding(.vertical, self.size == .padShort ? 12 : 24)
        .frame(maxWidth: .infinity, minHeight: size.height, alignment: .center)
    }

    @ViewBuilder private var counterColumnContent: some View {
        headerView
        serviceDetailsCard
        countingArea
    }

    /// The total, both counters and Add Round, kept together so they fit on
    /// one screen and can be scrolled into view as one.
    private var countingArea: some View {
        VStack(spacing: size == .pad ? 16 : 12) {
            grandTotalCard
            CounterRow(label: tr("Male"), count: $appState.male, color: .blue, size: size)
            CounterRow(label: tr("Female"), count: $appState.female, color: .pink, size: size)
            actionButtons
        }
        .id(CounterView.countingArea)
    }

    // MARK: - Shared subviews

    private var headerView: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("MTC Counter"))
                    .font(size == .pad ? .largeTitle.bold() : (large ? .title.bold() : .title2.bold()))
                Text(tr("MarThoma Church Attendance"))
                    .font(large ? .subheadline : .caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
        .padding(.top, 8)
        .disabled(locked)
        .opacity(locked ? 0.4 : 1)
    }

    /// Service details come first: tap to enter the date, parish, celebrant,
    /// sermon and reading before counting.
    private var serviceDetailsCard: some View {
        Button(action: { showingDetails = true }) {
            HStack(spacing: 12) {
                Image(systemName: "doc.text")
                    .font(.title3)
                    .foregroundColor(.indigo)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("SERVICE DETAILS"))
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(.secondary)
                    Text(appState.details.shownRecap)
                        .font(large ? .body.weight(.semibold) : .subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    if appState.details.parish.isEmpty && appState.details.celebrant.isEmpty {
                        Text(tr("Tap to add parish, celebrant and sermon"))
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal)
            .padding(.vertical, size == .pad ? 14 : 10)
            .frame(maxWidth: .infinity)
            .background(Color(.systemGray6))
            .cornerRadius(14)
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .opacity(locked ? 0.4 : 1)
        .accessibilityLabel("\(tr("Service details")): \(appState.details.shownRecap)")
        .accessibilityHint(tr("Opens the service details"))
    }

    private var lockButton: some View {
        Button(action: toggleLock) {
            Label(locked ? tr("Locked") : tr("Lock"), systemImage: locked ? "lock.fill" : "lock.open")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(locked ? Color.orange.opacity(0.18) : Color(.systemGray5))
                .foregroundColor(locked ? .orange : .secondary)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(locked ? Color.orange.opacity(0.6) : Color.clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(locked ? tr("Counting locked") : tr("Lock counting"))
        .accessibilityHint(locked ? tr("Unlocks the rest of the app")
                                  : tr("Only the counters and rounds will respond"))
    }

    private var grandTotalCard: some View {
        VStack(spacing: 4) {
            HStack {
                Text(tr("GRAND TOTAL"))
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(.secondary)
                Spacer()
                lockButton
            }
            Text("\(appState.grandTotal)")
                .font(.system(size: size.total, weight: .bold, design: .rounded))
                .foregroundColor(.indigo)
                .contentTransition(.numericText())
                .animation(.spring(response: 0.3), value: appState.grandTotal)
            Text("\(tr("Male")) \(appState.grandMale) · \(tr("Female")) \(appState.grandFemale)"
                 + (appState.rounds.isEmpty ? "" : " · " + tr("{n} round(s)", ["n": appState.rounds.count])))
                .font(large ? .subheadline : .caption)
                .foregroundColor(.secondary)
            if locked {
                Text(tr("Only the counters and rounds respond now. Tap Locked to unlock."))
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.orange)
                    .multilineTextAlignment(.center)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal)
        .padding(.vertical, size == .pad ? 20 : 12)
        .background(Color(.systemGray6))
        .cornerRadius(16)
    }

    private var actionButtons: some View {
        HStack(spacing: 12) {
            Button(action: {
                appState.addRound()
                UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
            }) {
                Label(tr("Add Round"), systemImage: "plus.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.indigo)

            Button(action: { showingSaveConfirm = true }) {
                Label(tr("Save Record"), systemImage: "square.and.arrow.down.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(.green)
            .disabled(appState.grandTotal == 0 || locked)
            .opacity(locked ? 0.4 : 1)
        }
        .controlSize(large ? .large : .regular)
        .font(large ? .title3.weight(.semibold) : .body)
    }
}

// MARK: - Counter Row

/// How big the counters are drawn: phone, iPad, or iPad on a short
/// (landscape) screen.
enum CounterSize {
    case phone, pad, padShort

    var total: CGFloat { switch self { case .phone: return 56; case .pad: return 88; case .padShort: return 68 } }
    var count: CGFloat { switch self { case .phone: return 44; case .pad: return 68; case .padShort: return 58 } }
    var countWidth: CGFloat { switch self { case .phone: return 80; case .pad: return 130; case .padShort: return 112 } }
    var button: CGFloat { switch self { case .phone: return 38; case .pad: return 56; case .padShort: return 48 } }
    var rowPadding: CGFloat { switch self { case .phone: return 12; case .pad: return 26; case .padShort: return 12 } }
}

/// The whole row is the +1 target (easier to hit while counting a moving
/// line without looking down). The − button stays for corrections, and its
/// tap never also adds one.
struct CounterRow: View {
    let label: String
    @Binding var count: Int
    let color: Color
    /// Bigger on iPad.
    var size = CounterSize.phone
    private var large: Bool { size != .phone }

    private func increment() {
        count += 1
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(large ? .title2.weight(.semibold) : .headline)
                    .foregroundColor(color)
                Text(tr("Tap anywhere to add +1"))
                    .font(large ? .footnote : .caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(AppLanguage.current == .malayalam ? 2 : 1) // longer in Malayalam
                    .minimumScaleFactor(0.8)
            }

            Spacer()

            Button(action: {
                if count > 0 {
                    count -= 1
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                }
            }) {
                Image(systemName: "minus.circle.fill")
                    .font(.system(size: size.button))
                    .foregroundColor(count > 0 ? color : Color(.systemGray4))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(tr("Subtract one {label}", ["label": label.lowercased()]))

            Text("\(count)")
                .font(.system(size: size.count, weight: .bold, design: .rounded))
                .foregroundColor(.primary)
                .frame(width: size.countWidth, alignment: .center)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .contentTransition(.numericText())
                .animation(.spring(response: 0.3), value: count)
                .accessibilityHidden(true)

            Image(systemName: "plus.circle.fill")
                .font(.system(size: size.button))
                .foregroundColor(color)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, large ? 24 : 16)
        .padding(.vertical, size.rowPadding)
        .background(color.opacity(0.08))
        .background(Color(.systemGray6))
        .cornerRadius(16)
        .contentShape(Rectangle())
        .onTapGesture(perform: increment)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(label): \(count)")
        .accessibilityHint(tr("Tap to add one"))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, increment)
    }
}

// MARK: - Rounds Section

struct RoundsSectionView: View {
    @EnvironmentObject var appState: AppState
    /// Bigger on iPad.
    var large = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(tr("Rounds"))
                    .font(large ? .title3.weight(.semibold) : .headline)
                Spacer()
                Text("\(tr("Total")): \(appState.roundTotal)")
                    .font(.subheadline.bold())
                    .foregroundColor(.indigo)
                Button(action: { appState.clearRounds() }) {
                    Text(tr("Clear"))
                        .font(.subheadline)
                        .foregroundColor(.red)
                }
                // Clearing every round is blocked while counting is locked.
                .disabled(appState.countingLocked)
                .opacity(appState.countingLocked ? 0.4 : 1)
            }

            ForEach(Array(appState.rounds.enumerated()), id: \.element.id) { index, round in
                HStack {
                    Text(tr("Round {n}", ["n": index + 1]))
                        .font(large ? .body : .subheadline)
                        .foregroundColor(.secondary)
                    Spacer()
                    Text(round.shownCounts)
                        .font(large ? .body.monospacedDigit() : .subheadline.monospacedDigit())
                    // Remove just this round (a miscount); works while locked.
                    Button(action: { appState.removeRound(id: round.id) }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(Color(.systemGray3))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tr("Remove round {n}", ["n": index + 1]))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, large ? 12 : 8)
                .background(Color(.systemGray6))
                .cornerRadius(10)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color(.systemGray4), lineWidth: 1)
        )
    }
}
