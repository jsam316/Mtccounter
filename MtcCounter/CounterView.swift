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

    /// Id of the counting area: the total, both counters and Add Round.
    private static let countingArea = "countingArea"

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    if horizontalSizeClass == .regular {
                        iPadContent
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
            .toolbar(.hidden, for: .navigationBar)
            // While locked the tab bar is hidden, so only counting is possible.
            .toolbar(locked ? .hidden : .visible, for: .tabBar)
        }
        .onAppear {
            #if DEBUG
            if ScreenshotMode.showDetails { showingDetails = true }
            #endif
        }
        .sheet(isPresented: $showingDetails, onDismiss: {
            // Back from the details: show the counters, ready to count.
            scrollToCounters += 1
        }) {
            ServiceDetailsView()
        }
        .confirmationDialog("Save this service?", isPresented: $showingSaveConfirm, titleVisibility: .visible) {
            Button("Save") { save() }
            Button("Edit service details") {
                // Let this dialog finish closing before the sheet opens.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showingDetails = true }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(saveSummary)
        }
        .alert("Saved", isPresented: Binding(get: { savedMessage != nil }, set: { if !$0 { savedMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(savedMessage ?? "")
        }
    }

    /// What is about to be saved, shown before saving.
    private var saveSummary: String {
        var lines = [appState.details.recap,
                     "Total \(appState.grandTotal) (Male \(appState.grandMale), Female \(appState.grandFemale))"]
        if !appState.offertory.isEmpty {
            lines.append("Offertory \(OffertoryMoney.plain(appState.offertory.totalMinor, appState.offertory.currencyInfo))")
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

    @ViewBuilder private var iPadContent: some View {
        if !appState.rounds.isEmpty {
            HStack(alignment: .top, spacing: 24) {
                VStack(spacing: 20) { counterColumnContent }
                RoundsSectionView()
            }
            .padding(24)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        } else {
            VStack(spacing: 20) { counterColumnContent }
                .padding(24)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder private var counterColumnContent: some View {
        headerView
        serviceDetailsCard
        countingArea
    }

    /// The total, both counters and Add Round, kept together so they fit on
    /// one screen and can be scrolled into view as one.
    private var countingArea: some View {
        VStack(spacing: 12) {
            grandTotalCard
            CounterRow(label: "Male", count: $appState.male, color: .blue)
            CounterRow(label: "Female", count: $appState.female, color: .pink)
            actionButtons
        }
        .id(CounterView.countingArea)
    }

    // MARK: - Shared subviews

    private var headerView: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("MTC Counter")
                    .font(.title2.bold())
                Text("MarThoma Church Attendance")
                    .font(.caption)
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
                    Text("SERVICE DETAILS")
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(.secondary)
                    Text(appState.details.recap)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    if appState.details.parish.isEmpty && appState.details.celebrant.isEmpty {
                        Text("Tap to add parish, celebrant and sermon")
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
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(Color(.systemGray6))
            .cornerRadius(14)
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .opacity(locked ? 0.4 : 1)
        .accessibilityLabel("Service details: \(appState.details.recap)")
        .accessibilityHint("Opens the service details")
    }

    private var lockButton: some View {
        Button(action: toggleLock) {
            Label(locked ? "Locked" : "Lock", systemImage: locked ? "lock.fill" : "lock.open")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(locked ? Color.orange.opacity(0.18) : Color(.systemGray5))
                .foregroundColor(locked ? .orange : .secondary)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(locked ? Color.orange.opacity(0.6) : Color.clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(locked ? "Counting locked" : "Lock counting")
        .accessibilityHint(locked ? "Unlocks the rest of the app"
                                  : "Only the counters and rounds will respond")
    }

    private var grandTotalCard: some View {
        VStack(spacing: 4) {
            HStack {
                Text("GRAND TOTAL")
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(.secondary)
                Spacer()
                lockButton
            }
            Text("\(appState.grandTotal)")
                .font(.system(size: 56, weight: .bold, design: .rounded))
                .foregroundColor(.indigo)
                .contentTransition(.numericText())
                .animation(.spring(response: 0.3), value: appState.grandTotal)
            Text("Male \(appState.grandMale) · Female \(appState.grandFemale)"
                 + (appState.rounds.isEmpty ? "" : " · \(appState.rounds.count) round(s)"))
                .font(.caption)
                .foregroundColor(.secondary)
            if locked {
                Text("Only the counters and rounds respond now. Tap Locked to unlock.")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.orange)
                    .multilineTextAlignment(.center)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal)
        .padding(.vertical, 12)
        .background(Color(.systemGray6))
        .cornerRadius(16)
    }

    private var actionButtons: some View {
        HStack(spacing: 12) {
            Button(action: {
                appState.addRound()
                UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
            }) {
                Label("Add Round", systemImage: "plus.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.indigo)

            Button(action: { showingSaveConfirm = true }) {
                Label("Save Record", systemImage: "square.and.arrow.down.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(.green)
            .disabled(appState.grandTotal == 0 || locked)
            .opacity(locked ? 0.4 : 1)
        }
    }
}

// MARK: - Counter Row

/// The whole row is the +1 target (easier to hit while counting a moving
/// line without looking down). The − button stays for corrections, and its
/// tap never also adds one.
struct CounterRow: View {
    let label: String
    @Binding var count: Int
    let color: Color

    private func increment() {
        count += 1
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.headline)
                    .foregroundColor(color)
                Text("Tap anywhere to add +1")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }

            Spacer()

            Button(action: {
                if count > 0 {
                    count -= 1
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                }
            }) {
                Image(systemName: "minus.circle.fill")
                    .font(.system(size: 38))
                    .foregroundColor(count > 0 ? color : Color(.systemGray4))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Subtract one \(label.lowercased())")

            Text("\(count)")
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .foregroundColor(.primary)
                .frame(width: 80, alignment: .center)
                .contentTransition(.numericText())
                .animation(.spring(response: 0.3), value: count)
                .accessibilityHidden(true)

            Image(systemName: "plus.circle.fill")
                .font(.system(size: 38))
                .foregroundColor(color)
                .accessibilityHidden(true)
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
        .background(color.opacity(0.08))
        .background(Color(.systemGray6))
        .cornerRadius(16)
        .contentShape(Rectangle())
        .onTapGesture(perform: increment)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(label): \(count)")
        .accessibilityHint("Tap to add one")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, increment)
    }
}

// MARK: - Rounds Section

struct RoundsSectionView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Rounds")
                    .font(.headline)
                Spacer()
                Text("Total: \(appState.roundTotal)")
                    .font(.subheadline.bold())
                    .foregroundColor(.indigo)
                Button(action: { appState.clearRounds() }) {
                    Text("Clear")
                        .font(.subheadline)
                        .foregroundColor(.red)
                }
                // Clearing every round is blocked while counting is locked.
                .disabled(appState.countingLocked)
                .opacity(appState.countingLocked ? 0.4 : 1)
            }

            ForEach(Array(appState.rounds.enumerated()), id: \.element.id) { index, round in
                HStack {
                    Text("Round \(index + 1)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("\(round.male)M  \(round.female)F  = \(round.total)")
                        .font(.subheadline.monospacedDigit())
                    // Remove just this round (a miscount); works while locked.
                    Button(action: { appState.removeRound(id: round.id) }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(Color(.systemGray3))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove round \(index + 1)")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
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
