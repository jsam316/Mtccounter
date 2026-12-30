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
    @State private var signing: Int?

    private var sheet: Offertory { appState.offertory }
    /// One signature locks the sheet until it is cleared; both lock it for good.
    private var signed: Bool { sheet.isReadOnly }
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
                        .disabled(signed)
                    }
                    HStack {
                        Text("\(column.title) total").font(.caption)
                        Spacer()
                        Text(OffertoryMoney.format(sheet.total(of: column), info))
                            .font(.caption.monospacedDigit().bold())
                    }
                } header: {
                    Text(info.code)
                } footer: {
                    if sheet.locked {
                        Label("Signatures done. The offertory can no longer be changed.", systemImage: "lock.fill")
                            .foregroundColor(.orange)
                    } else if signed {
                        Label("Signed. Clear the signatures to change the counts.", systemImage: "lock.fill")
                            .foregroundColor(.orange)
                    }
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
                    ForEach(0..<2, id: \.self) { index in
                        signatureRow(index)
                    }
                } header: {
                    Text("Signatures")
                } footer: {
                    Text(sheet.isEmpty ? "Count the offertory first, then sign." : "Tap a box to sign.")
                }

                Section {
                    Button(action: {
                        WKInterfaceDevice.current().play(link.send(sheet) ? .success : .failure)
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
                    .disabled(signed)
                    Button(role: .destructive, action: { showingClearConfirm = true }) {
                        Label(sheet.locked ? "Start a new sheet" : "Clear sheet", systemImage: "trash")
                    }
                    .disabled(sheet.isEmpty || (signed && !sheet.locked))
                    .id("clear")
                } footer: {
                    Text("The signatures go with the sheet. Make the PDF on the iPhone.")
                }
            }
            #if DEBUG
            .watchScreenshotScroll()
            .watchScreenshotUnits()
            .onAppear { if WatchScreenshotMode.opens("sign") { signing = 0 } }
            #endif
            .navigationTitle("Offertory")
            // "Sent" is about the sheet as it was: drop it once that changes.
            .onChange(of: sheet) { _ in link.status = nil }
            .fullScreenCover(isPresented: Binding(get: { signing != nil }, set: { if !$0 { signing = nil } })) {
                if let index = signing {
                    WatchSignView(index: index)
                }
            }
            .confirmationDialog(sheet.locked ? "Start a new sheet? The signed one is removed from the watch." : "Clear the offertory sheet?",
                                isPresented: $showingClearConfirm) {
                Button(sheet.locked ? "Start a new sheet" : "Clear", role: .destructive) {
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

// MARK: - Signatures

extension WatchOffertoryView {
    /// One signature: a small preview (tap to sign), its name and Clear.
    @ViewBuilder func signatureRow(_ index: Int) -> some View {
        let signature = sheet.signatures.indices.contains(index) ? sheet.signatures[index] : OffertorySignature()
        VStack(alignment: .leading, spacing: 4) {
            Text("Signature (\(index + 1))").font(.caption2).foregroundColor(.secondary)
            Button(action: { signing = index }) {
                ZStack {
                    Color.white
                    if signature.isSigned {
                        SignatureShape(strokes: signature.strokes)
                            .stroke(OffertorySignature.ink(signature.color).color,
                                    style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                    } else {
                        Text(sheet.isEmpty ? "Count first" : "Tap to sign")
                            .font(.caption2)
                            .foregroundColor(.gray)
                    }
                }
                .aspectRatio(CGFloat(OffertorySignature.aspect), contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .buttonStyle(.plain)
            .disabled(sheet.isEmpty)
            .accessibilityLabel(signature.isSigned ? "Signature \(index + 1), signed" : "Sign signature \(index + 1)")
            TextField("Name (optional)", text: Binding(
                get: { signature.name },
                set: { appState.setSignatureName(index, $0) }))
                .font(.caption)
            if signature.isSigned {
                Button(role: .destructive, action: {
                    appState.clearSignature(index)
                    WKInterfaceDevice.current().play(.click)
                }) {
                    Label("Clear", systemImage: "xmark")
                        .font(.caption)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

/// Full screen, so a stroke can't page the watch to another screen: sign in
/// the white box, pick the pen colour, then Done.
struct WatchSignView: View {
    @EnvironmentObject var appState: WatchAppState
    @Environment(\.dismiss) private var dismiss
    let index: Int

    private var signature: OffertorySignature {
        appState.offertory.signatures.indices.contains(index) ? appState.offertory.signatures[index] : OffertorySignature()
    }

    var body: some View {
        VStack(spacing: 6) {
            SignaturePad(strokes: signature.strokes,
                         color: OffertorySignature.ink(signature.color).color,
                         enabled: !appState.offertory.isEmpty) { stroke in
                appState.addSignatureStroke(index, stroke)
            }
            .accessibilityLabel("Signature \(index + 1) box")
            HStack(spacing: 8) {
                ForEach(OffertorySignature.inks, id: \.key) { ink in
                    Button(action: { appState.setSignatureColor(index, ink.key) }) {
                        Circle()
                            .fill(ink.color)
                            .frame(width: 22, height: 22)
                            // The dark inks need an edge to show on black.
                            .overlay(Circle().stroke(signature.color == ink.key ? Color.white : Color.gray,
                                                     lineWidth: signature.color == ink.key ? 2 : 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(ink.title) pen")
                }
                Spacer(minLength: 0)
                Button(action: { appState.clearSignature(index) }) {
                    Image(systemName: "arrow.uturn.backward")
                }
                .buttonStyle(.plain)
                .disabled(!signature.isSigned)
                .accessibilityLabel("Clear signature")
            }
            // Small, to leave the box as much room as possible.
            Button("Done") { dismiss() }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .tint(.indigo)
        }
        .padding(.horizontal, 4)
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

    private var signed: Bool { appState.offertory.isReadOnly }

    private func set(_ n: Int) {
        guard !signed else { return }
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
                .minimumScaleFactor(0.7)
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
                .disabled(units == 0 || signed)
                .accessibilityLabel("One fewer")
                Button(action: { set(units + 1); WKInterfaceDevice.current().play(.click) }) {
                    Image(systemName: "plus")
                }
                .tint(.indigo)
                .disabled(signed)
                .accessibilityLabel("One more")
            }
            Text(OffertoryMoney.plain(units * info.minorUnits(of: label), info))
                .font(.caption.monospacedDigit())
                .foregroundColor(.secondary)
        }
        .onAppear { crown = Double(units) }
        .onChange(of: crown) { value in
            let n = Int(value.rounded())
            guard n != units else { return }
            if signed { crown = Double(units); return } // a signed sheet can't change
            appState.offertory.setUnits(min(max(0, n), Offertory.maxUnits), column, label)
        }
    }
}

// MARK: - Statistics

/// Offertory statistics from the iPhone's saved records: this month, this
/// year or all time, one currency at a time.
struct WatchOffertoryStatsView: View {
    @EnvironmentObject var appState: WatchAppState
    @State private var periodKey = "month"
    @State private var currency = ""

    var body: some View {
        NavigationStack {
            List {
                if let report = appState.offertoryStats {
                    let period = report.periods.first { $0.key == periodKey } ?? report.periods.first
                    Picker("Period", selection: $periodKey) {
                        ForEach(report.periods, id: \.key) { p in
                            Text(p.label).tag(p.key)
                        }
                    }
                    if let period = period, !period.figures.isEmpty {
                        let figures = period.figures.first { $0.currency == currency } ?? period.figures[0]
                        figuresSection(figures, currencies: period.figures.map { $0.currency })
                    } else {
                        Text("No offertory recorded in this period.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Text("From the iPhone, \(report.generatedAt.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .id("updated")
                } else {
                    Text("Open MTC Counter on the iPhone to see the offertory statistics here.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            #if DEBUG
            .watchScreenshotScroll()
            #endif
            .navigationTitle("Statistics")
        }
    }

    @ViewBuilder private func figuresSection(_ f: OffertoryStatsReport.Figures, currencies: [String]) -> some View {
        let info = f.currencyInfo
        if currencies.count > 1 {
            Picker("Currency", selection: Binding(get: { f.currency }, set: { currency = $0 })) {
                ForEach(currencies, id: \.self) { c in Text(c).tag(c) }
            }
        }
        Section {
            VStack(alignment: .leading, spacing: 2) {
                Text(OffertoryMoney.plain(f.total, info))
                    .font(.headline.monospacedDigit())
                    .foregroundColor(.green)
                Text("Total offertory").font(.caption2).foregroundColor(.secondary)
            }
            row("Services", "\(f.services)")
            row("Average", OffertoryMoney.format(f.average, info))
            row("Highest", OffertoryMoney.format(f.highest, info))
            row("Lowest", OffertoryMoney.format(f.lowest, info))
        }
        Section("By type") {
            ForEach(f.columnsShown, id: \.self) { col in
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(col.title).font(.caption)
                        Spacer()
                        Text("\(f.share(col))%").font(.caption2).foregroundColor(.secondary)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.gray.opacity(0.3))
                            Capsule().fill(Color.green)
                                .frame(width: geo.size.width * CGFloat(f.share(col)) / 100)
                        }
                    }
                    .frame(height: 4)
                    Text(OffertoryMoney.format(f.amount(col), info))
                        .font(.caption2.monospacedDigit())
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.caption)
            Spacer()
            Text(value).font(.caption.monospacedDigit())
        }
    }
}
