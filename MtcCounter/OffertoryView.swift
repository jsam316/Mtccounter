import SwiftUI

/// The offertory counting sheet for the service in progress, laid out like
/// the church's paper form: pick a column, then enter how many of each note
/// or coin were counted. Amounts, totals and the amount in words follow.
struct OffertoryView: View {
    @EnvironmentObject var appState: AppState

    /// Column on screen: one of the counted columns' raw value, or "total".
    @State private var selected = OffertoryColumn.offertory.rawValue
    @State private var shareItems: [Any] = []
    @State private var showingShare = false
    @State private var pendingCurrency: String?
    @State private var confirmingNewSheet = false

    private var sheet: Offertory { appState.offertory }
    private var info: OffertoryCurrency { sheet.currencyInfo }
    /// Signed, so nothing on the sheet but the signatures can change.
    private var signed: Bool { sheet.isReadOnly }
    private var selectedColumn: OffertoryColumn? { OffertoryColumn(rawValue: selected) }

    private struct Tab: Identifiable {
        let id: String
        let title: String
    }

    private var tabs: [Tab] {
        OffertoryColumn.allCases.map { Tab(id: $0.rawValue, title: sheet.shownTitle(of: $0)) }
            + [Tab(id: "total", title: tr("Total", context: "offertory"))]
    }

    var body: some View {
        NavigationStack {
            Form {
                headingSection
                columnPickerSection
                rowsSection
                totalsSection
                signatureSection
                exportSection
            }
            .readableWidth()
            .navigationTitle(tr("Offertory"))
            .sheet(isPresented: $showingShare) {
                ActivityView(activityItems: shareItems)
            }
            .confirmationDialog(
                tr("Change currency?"),
                isPresented: Binding(get: { pendingCurrency != nil }, set: { if !$0 { pendingCurrency = nil } }),
                titleVisibility: .visible
            ) {
                Button(tr("Change and drop those counts"), role: .destructive) {
                    if let code = pendingCurrency { appState.setOffertoryCurrency(code) }
                    pendingCurrency = nil
                }
                Button(tr("Cancel"), role: .cancel) { pendingCurrency = nil }
            } message: {
                Text(tr("Some notes or coins you counted don't exist in the new currency. Their counts will be removed."))
            }
        }
    }

    // MARK: - Heading: currency, venue, special name, date

    private var currencyBinding: Binding<String> {
        Binding(get: { sheet.currency }, set: { code in
            guard code != sheet.currency else { return }
            if sheet.losesCounts(changingTo: code) { pendingCurrency = code } else { appState.setOffertoryCurrency(code) }
        })
    }

    private var headingSection: some View {
        Section {
            Picker(tr("Currency"), selection: currencyBinding) {
                ForEach(OffertoryData.currencies, id: \.code) { c in
                    Text("\(c.code) – \(c.name)").tag(c.code)
                }
            }
            TextField(tr("Venue (e.g. Hall of Peace)"), text: $appState.offertory.venue)
            TextField(tr("Special column name (e.g. Harvest Festival)"), text: $appState.offertory.specialLabel)
            LabeledContent(tr("Service"), value: appState.details.shownRecap)
        } header: {
            Text(tr("Sheet"))
        } footer: {
            if sheet.locked {
                Label(tr("Signatures done. The offertory can no longer be changed."), systemImage: "lock.fill")
                    .foregroundColor(.orange)
            } else if signed {
                Label(tr("Signed. Clear the signatures to change the counts."), systemImage: "lock.fill")
                    .foregroundColor(.orange)
            } else {
                Text(tr("The date and church name on the sheet come from Service details on the Counter tab."))
            }
        }
        .disabled(signed)
    }

    // MARK: - Column picker (the form's columns as chips)

    private var columnPickerSection: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(tabs) { tab in
                        Button(action: { selected = tab.id }) {
                            Text(tab.title)
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(selected == tab.id ? Color.indigo : Color.secondary.opacity(0.15))
                                .foregroundColor(selected == tab.id ? Color.white : Color.primary)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    // MARK: - One row per note or coin

    private func unitsBinding(_ column: OffertoryColumn, _ label: String) -> Binding<String> {
        Binding(get: {
            let n = sheet.units(column, label)
            return n == 0 ? "" : String(n)
        }, set: { text in
            let digits = String(text.filter { $0.isASCII && $0.isNumber }.prefix(5))
            appState.offertory.setUnits(Int(digits) ?? 0, column, label)
        })
    }

    private var rowsSection: some View {
        let column = selectedColumn
        let columnTitle = column.map { sheet.shownTitle(of: $0) } ?? tr("Total", context: "offertory")
        let columnTotal = column.map { sheet.total(of: $0) } ?? sheet.totalMinor
        return Section {
            ForEach(info.denominations, id: \.self) { label in
                let units = column.map { sheet.units($0, label) } ?? sheet.totalUnits(label)
                HStack(spacing: 10) {
                    Text(label)
                        .font(.body.weight(.semibold))
                        .frame(width: 64, alignment: .leading)
                    Text("×")
                        .foregroundColor(.secondary)
                    if let column = column {
                        TextField("0", text: unitsBinding(column, label))
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.center)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 76)
                            .disabled(signed)
                            .accessibilityLabel(tr("{note} units", ["note": label]))
                    } else {
                        Text(units == 0 ? "–" : "\(units)")
                            .font(.body.weight(.semibold))
                            .frame(width: 76)
                    }
                    Spacer(minLength: 4)
                    Text(units == 0 ? "–" : OffertoryMoney.format(units * info.minorUnits(of: label), info))
                        .monospacedDigit()
                        .foregroundColor(units == 0 ? Color.secondary : Color.primary)
                }
            }
            HStack {
                Text("\(columnTitle) \(info.code)").fontWeight(.bold)
                Spacer()
                Text(OffertoryMoney.format(columnTotal, info)).fontWeight(.bold).monospacedDigit()
            }
        } header: {
            // Lined up with the columns below.
            HStack(spacing: 10) {
                Text(tr("Note / coin"))
                    .fixedSize()
                    .frame(width: 64, alignment: .leading)
                Text("×").hidden()
                Text(tr("Unit"))
                    .frame(width: 76)
                Spacer(minLength: 4)
                Text(info.code)
            }
        }
    }

    // MARK: - Totals and amount in words

    private var totalsSection: some View {
        Section(tr("Totals")) {
            ForEach(OffertoryColumn.allCases, id: \.rawValue) { column in
                HStack {
                    Text(sheet.shownTitle(of: column))
                    Spacer()
                    Text(OffertoryMoney.format(sheet.total(of: column), info))
                        .monospacedDigit()
                        .foregroundColor(.secondary)
                }
            }
            HStack {
                Text("\(tr("Total", context: "offertory")) \(info.code)").fontWeight(.bold)
                Spacer()
                Text(OffertoryMoney.format(sheet.totalMinor, info)).fontWeight(.bold).monospacedDigit()
            }
            if !sheet.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("Amount in words")).font(.caption).foregroundColor(.secondary)
                    Text(OffertoryMoney.inWords(sheet.totalMinor, info)).font(.subheadline)
                }
            }
        }
    }

    // MARK: - Signatures

    private var signatureSection: some View {
        Section {
            ForEach(0..<2, id: \.self) { index in
                signatureBox(index)
            }
            if sheet.locked {
                Button(role: .destructive, action: { confirmingNewSheet = true }) {
                    Label(tr("Start a new sheet"), systemImage: "doc.badge.plus")
                }
                .confirmationDialog(tr("Start a new sheet?"), isPresented: $confirmingNewSheet, titleVisibility: .visible) {
                    Button(tr("Start a new sheet"), role: .destructive) { appState.clearOffertory() }
                    Button(tr("Cancel"), role: .cancel) {}
                } message: {
                    Text(tr("The signed sheet's counts and signatures will be removed. To keep them, save the record first."))
                }
            }
        } header: {
            Text(tr("Signatures"))
        } footer: {
            Text(sheet.isEmpty
                 ? tr("Count the offertory first, then sign.")
                 : tr("Sign with a finger. The first signature locks the counts. After both, they can no longer be changed."))
        }
    }

    private func inkColor(_ key: String) -> Color {
        OffertorySignature.ink(key).color
    }

    private func signatureBox(_ index: Int) -> some View {
        let signature = sheet.signatures.indices.contains(index) ? sheet.signatures[index] : OffertorySignature()
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text("\(tr("Signature")) (\(index + 1))").font(.subheadline.weight(.semibold))
                Spacer()
                ForEach(OffertorySignature.inks, id: \.key) { ink in
                    Button(action: { setInk(index, ink.key) }) {
                        Circle()
                            .fill(inkColor(ink.key))
                            .frame(width: 24, height: 24)
                            .overlay(Circle().stroke(Color.indigo, lineWidth: signature.color == ink.key ? 3 : 0).padding(-3))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tr("{ink} pen", ["ink": tr(ink.title)]))
                }
                if signature.isSigned {
                    Button(tr("Clear"), role: .destructive) { clearSignature(index) }
                        .buttonStyle(.borderless)
                        .font(.subheadline)
                }
            }
            SignaturePad(strokes: signature.strokes, color: inkColor(signature.color), enabled: !sheet.isEmpty,
                         prompt: tr("Sign here"), boxLabel: tr("Signature box")) { stroke in
                addStroke(index, stroke)
            }
            TextField(tr("Name (optional)"), text: nameBinding(index))
                .textFieldStyle(.roundedBorder)
        }
        .padding(.vertical, 4)
    }

    private func nameBinding(_ index: Int) -> Binding<String> {
        Binding(get: {
            sheet.signatures.indices.contains(index) ? sheet.signatures[index].name : ""
        }, set: { name in
            guard appState.offertory.signatures.indices.contains(index) else { return }
            appState.offertory.signatures[index].name = String(name.prefix(60))
        })
    }

    private func setInk(_ index: Int, _ key: String) {
        guard appState.offertory.signatures.indices.contains(index), OffertorySignature.isInk(key) else { return }
        appState.offertory.signatures[index].color = key
    }

    private func addStroke(_ index: Int, _ stroke: [Int]) {
        guard !appState.offertory.isEmpty,
              appState.offertory.signatures.indices.contains(index),
              appState.offertory.signatures[index].strokes.count < OffertorySignature.maxStrokes,
              stroke.count >= 2 else { return }
        appState.offertory.signatures[index].strokes.append(stroke)
    }

    private func clearSignature(_ index: Int) {
        guard appState.offertory.signatures.indices.contains(index) else { return }
        appState.offertory.signatures[index].strokes = []
    }

    // MARK: - PDF

    private var exportSection: some View {
        Section {
            Button(action: exportPDF) {
                Label(tr("Offertory PDF"), systemImage: "doc.richtext")
            }
            .disabled(sheet.isEmpty)
        } footer: {
            Text(tr("The sheet is saved with the service when you save the record on the Counter tab."))
        }
    }

    private func exportPDF() {
        let iso = appState.details.isoDate
        let report = sheet.report(parish: appState.offertoryChurchName, isoDate: iso)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("MTC_Offertory_\(iso).pdf")
        do {
            try OffertoryPDF.data(for: report).write(to: url, options: .atomic)
            shareItems = [url]
            showingShare = true
        } catch {
            // Sharing the data itself still works if the file can't be written.
            shareItems = [OffertoryPDF.data(for: report)]
            showingShare = true
        }
    }
}
