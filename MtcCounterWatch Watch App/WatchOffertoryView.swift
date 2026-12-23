import SwiftUI
import WatchKit

/// The offertory counting sheet on the Watch: pick a column, then set how
/// many of each note or coin were counted (tap a row, then use + / − or the
/// Digital Crown). Totals and the amount in words follow. Send to iPhone
/// passes the sheet to the iPhone app for signing and the PDF.
struct WatchOffertoryView: View {
    @EnvironmentObject var appState: WatchAppState
    @ObservedObject private var link = WatchLink.shared
    @State private var column: OffertoryColumn = .offertory
    @State private var showingClearConfirm = false
    @State private var pendingCurrency: String?

    private var sheet: Offertory { appState.offertory }
    private var info: OffertoryCurrency { sheet.currencyInfo }

    private var currencyBinding: Binding<String> {
        Binding(get: { sheet.currency }, set: { code in
            guard code != sheet.currency else { return }
            if sheet.losesCounts(changingTo: code) { pendingCurrency = code } else { appState.setOffertoryCurrency(code) }
        })
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(OffertoryMoney.plain(sheet.totalMinor, info))
                            .font(.headline.monospacedDigit())
                            .foregroundColor(.green)
                        Text("Total offertory")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }

                Section {
                    Picker("Column", selection: $column) {
                        ForEach(OffertoryColumn.allCases, id: \.self) { col in
                            Text(col.title).tag(col)
                        }
                    }
                    ForEach(info.denominations, id: \.self) { label in
                        let units = sheet.units(column, label)
                        NavigationLink(destination: WatchUnitsView(column: column, label: label)) {
                            HStack {
                                Text(label).fontWeight(.semibold)
                                Spacer()
                                Text(units == 0 ? "–" : "×\(units)")
                                    .monospacedDigit()
                                    .foregroundColor(units == 0 ? Color.secondary : Color.primary)
                            }
                        }
                    }
                    HStack {
                        Text("\(column.title) total").font(.caption)
                        Spacer()
                        Text(OffertoryMoney.format(sheet.total(of: column), info))
                            .font(.caption.monospacedDigit().bold())
                    }
                } header: {
                    Text(info.code)
                }

                if !sheet.isEmpty {
                    Section("Totals") {
                        ForEach(sheet.printedColumns, id: \.self) { col in
                            HStack {
                                Text(col.title).font(.caption)
                                Spacer()
                                Text(OffertoryMoney.format(sheet.total(of: col), info)).font(.caption.monospacedDigit())
                            }
                        }
                        Text(OffertoryMoney.inWords(sheet.totalMinor, info))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }

                Section {
                    Button(action: {
                        link.send(sheet)
                        WKInterfaceDevice.current().play(.success)
                    }) {
                        Label("Send to iPhone", systemImage: "iphone.and.arrow.forward")
                    }
                    .disabled(sheet.isEmpty)
                    if let status = link.status {
                        Text(status).font(.caption2).foregroundColor(.secondary)
                    }
                    Picker("Currency", selection: currencyBinding) {
                        ForEach(OffertoryData.currencies, id: \.code) { c in
                            Text(c.code).tag(c.code)
                        }
                    }
                    Button(role: .destructive, action: { showingClearConfirm = true }) {
                        Label("Clear sheet", systemImage: "trash")
                    }
                    .disabled(sheet.isEmpty)
                } footer: {
                    Text("Sign and print the sheet on the iPhone.")
                }
            }
            .navigationTitle("Offertory")
            .confirmationDialog("Clear the offertory sheet?", isPresented: $showingClearConfirm) {
                Button("Clear", role: .destructive) {
                    appState.clearOffertory()
                    WKInterfaceDevice.current().play(.failure)
                }
            }
            .confirmationDialog("Change currency?",
                                isPresented: Binding(get: { pendingCurrency != nil }, set: { if !$0 { pendingCurrency = nil } })) {
                Button("Change and drop those counts", role: .destructive) {
                    if let code = pendingCurrency { appState.setOffertoryCurrency(code) }
                    pendingCurrency = nil
                }
            } message: {
                Text("Some notes or coins counted don't exist in the new currency.")
            }
        }
    }
}

/// How many of one note or coin: + / − or turn the Digital Crown.
struct WatchUnitsView: View {
    @EnvironmentObject var appState: WatchAppState
    let column: OffertoryColumn
    let label: String
    @State private var crown: Double = 0

    private var info: OffertoryCurrency { appState.offertory.currencyInfo }
    private var units: Int { appState.offertory.units(column, label) }

    private func set(_ n: Int) {
        let clamped = min(max(0, n), Offertory.maxUnits)
        appState.offertory.setUnits(clamped, column, label)
        if Int(crown.rounded()) != clamped { crown = Double(clamped) }
    }

    var body: some View {
        VStack(spacing: 6) {
            Text("\(label) \(info.code) · \(column.title)")
                .font(.caption2)
                .foregroundColor(.secondary)
                .lineLimit(1)
            Text("\(units)")
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .monospacedDigit()
                .focusable()
                .digitalCrownRotation($crown, from: 0, through: Double(Offertory.maxUnits), by: 1,
                                      sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: true)
                .accessibilityLabel("\(units) of \(label)")
            HStack(spacing: 10) {
                Button(action: { set(units - 1); WKInterfaceDevice.current().play(.click) }) {
                    Image(systemName: "minus")
                }
                .disabled(units == 0)
                .accessibilityLabel("One fewer")
                Button(action: { set(units + 1); WKInterfaceDevice.current().play(.click) }) {
                    Image(systemName: "plus")
                }
                .tint(.indigo)
                .accessibilityLabel("One more")
            }
            Text(OffertoryMoney.plain(units * info.minorUnits(of: label), info))
                .font(.caption.monospacedDigit())
                .foregroundColor(.secondary)
        }
        .onAppear { crown = Double(units) }
        .onChange(of: crown) { value in
            let n = Int(value.rounded())
            if n != units { appState.offertory.setUnits(min(max(0, n), Offertory.maxUnits), column, label) }
        }
    }
}
