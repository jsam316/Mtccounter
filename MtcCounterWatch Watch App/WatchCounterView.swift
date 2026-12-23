import SwiftUI
import WatchKit

struct WatchCounterView: View {
    @EnvironmentObject var appState: WatchAppState

    var body: some View {
        VStack(spacing: 4) {
            // Grand total (a lock shows beside it while counting is locked)
            HStack(spacing: 4) {
                if appState.countingLocked {
                    Image(systemName: "lock.fill")
                        .font(.caption)
                        .foregroundColor(.orange)
                        .accessibilityLabel("Locked")
                }
                Text("\(appState.grandTotal)")
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .foregroundColor(.indigo)
                    .contentTransition(.numericText())
                    .animation(.spring(response: 0.3), value: appState.grandTotal)
            }

            // Male and female across every round and the current count
            Text("M \(appState.grandMale)  ·  F \(appState.grandFemale)")
                .font(.caption2.monospacedDigit())
                .foregroundColor(.secondary)

            Divider()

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
        .navigationTitle("MTC")
        .navigationBarTitleDisplayMode(.inline)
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
