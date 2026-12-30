import SwiftUI
import WatchKit

struct WatchCounterView: View {
    @EnvironmentObject var appState: WatchAppState

    /// Shorter watches (40 to 44 mm) have no room for the total below the
    /// clock, so there it goes beside the clock, using the whole screen.
    private static let compact = WKInterfaceDevice.current().screenBounds.height < 235

    var body: some View {
        if Self.compact {
            VStack(spacing: 4) {
                VStack(alignment: .leading, spacing: 0) {
                    grandTotal(size: 34)
                        .frame(height: 36)
                        .padding(.trailing, 54) // the clock
                    split
                }
                .padding(.leading, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
                controls
            }
            .padding(.top, 8)
            .padding(.bottom, 17) // the page dots
            .padding(.horizontal, 2)
            .ignoresSafeArea()
        } else {
            VStack(spacing: 4) {
                grandTotal(size: 40)
                    .fixedSize() // full size, never squeezed by the rows below
                split
                Divider()
                controls
            }
        }
    }

    /// Grand total (a lock shows beside it while counting is locked).
    private func grandTotal(size: CGFloat) -> some View {
        HStack(spacing: 4) {
            if appState.countingLocked {
                Image(systemName: "lock.fill")
                    .font(.caption)
                    .foregroundColor(.orange)
                    .accessibilityLabel("Locked")
            }
            Text("\(appState.grandTotal)")
                .font(.system(size: size, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundColor(.indigo)
                .contentTransition(.numericText())
                .animation(.spring(response: 0.3), value: appState.grandTotal)
        }
    }

    /// Male and female across every round and the current count.
    private var split: some View {
        Text("M \(appState.grandMale)  ·  F \(appState.grandFemale)")
            .font(.caption2.monospacedDigit())
            .foregroundColor(.secondary)
            .lineLimit(1)
    }

    /// The two counters, + Round and the lock.
    private var controls: some View {
        VStack(spacing: 4) {
            // Male row
            CounterRowWatch(
                label: "M",
                count: $appState.male,
                color: .blue
            )

            // Female row
            CounterRowWatch(
                label: "F",
                count: $appState.female,
                color: .pink
            )

            HStack(spacing: 6) {
                // Add round button
                Button(action: {
                    // Nothing counted: no empty round, and a different tap to say so.
                    WKInterfaceDevice.current().play(appState.addRound() ? .success : .failure)
                }) {
                    Label("+ Round", systemImage: "plus.circle")
                        .font(.caption.bold())
                }
                .buttonStyle(.borderedProminent)
                .tint(.indigo)

                // Counting lock
                Button(action: {
                    appState.countingLocked.toggle()
                    WKInterfaceDevice.current().play(appState.countingLocked ? .directionDown : .directionUp)
                }) {
                    Image(systemName: appState.countingLocked ? "lock.fill" : "lock.open")
                        .font(.caption.bold())
                        .foregroundColor(appState.countingLocked ? .orange : .secondary)
                }
                .buttonStyle(.bordered)
                .tint(appState.countingLocked ? .orange : .gray)
                .frame(width: 44)
                .accessibilityLabel(appState.countingLocked ? "Counting locked. Tap to unlock" : "Lock counting")
            }
        }
    }
}

// MARK: - Watch Counter Row

/// Tap anywhere on the row to add one; the − button corrects.
struct CounterRowWatch: View {
    let label: String
    @Binding var count: Int
    let color: Color

    private func increment() {
        count += 1
        WKInterfaceDevice.current().play(.click)
    }

    var body: some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.caption.bold())
                .foregroundColor(color)
                .frame(width: 14)

            Button(action: {
                if count > 0 {
                    count -= 1
                    WKInterfaceDevice.current().play(.click)
                }
            }) {
                Image(systemName: "minus.circle.fill")
                    .foregroundColor(count > 0 ? color : Color(.darkGray))
                    .font(.title3)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Subtract one")

            Text("\(count)")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundColor(.primary)
                .frame(minWidth: 32, alignment: .center)
                .contentTransition(.numericText())
                .animation(.spring(response: 0.3), value: count)

            Spacer(minLength: 0)

            Image(systemName: "plus.circle.fill")
                .foregroundColor(color)
                .font(.title3)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .background(color.opacity(0.15))
        .cornerRadius(10)
        .contentShape(Rectangle())
        .onTapGesture(perform: increment)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Tap to add one")
        .accessibilityAction(.default, increment)
    }
}
