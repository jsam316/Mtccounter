import SwiftUI

struct HistoryView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var searchText = ""
    @State private var selectedRecordID: UUID?

    var filteredRecords: [AttendanceRecord] {
        guard !searchText.isEmpty else { return appState.records }
        return appState.records.filter {
            $0.celebrant.localizedCaseInsensitiveContains(searchText) ||
            $0.service.localizedCaseInsensitiveContains(searchText) ||
            $0.parish.localizedCaseInsensitiveContains(searchText) ||
            $0.date.localizedCaseInsensitiveContains(searchText) ||
            $0.shownDate.localizedCaseInsensitiveContains(searchText) ||
            $0.scriptureReference.localizedCaseInsensitiveContains(searchText) ||
            $0.sermon.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        if horizontalSizeClass == .regular {
            NavigationSplitView {
                sidebarContent
                    .navigationTitle(tr("History"))
            } detail: {
                splitDetailContent
            }
        } else {
            NavigationStack {
                phoneListContent
                    .navigationTitle(tr("History"))
            }
        }
    }

    // MARK: - iPad sidebar list

    @ViewBuilder private var sidebarContent: some View {
        if appState.records.isEmpty {
            emptyState
        } else {
            List(selection: $selectedRecordID) {
                ForEach(filteredRecords) { record in
                    RecordRow(record: record)
                        .tag(record.id)
                }
                .onDelete { offsets in
                    let ids = offsets.map { filteredRecords[$0].id }
                    ids.forEach { appState.deleteRecord(id: $0) }
                }
            }
            .searchable(text: $searchText, prompt: tr("Search by date, celebrant, parish…"))
        }
    }

    // MARK: - iPad detail pane

    @ViewBuilder private var splitDetailContent: some View {
        if let id = selectedRecordID,
           let record = appState.records.first(where: { $0.id == id }) {
            RecordDetailView(record: record)
        } else {
            VStack(spacing: 12) {
                Image(systemName: "clock")
                    .font(.system(size: 52))
                    .foregroundColor(.secondary)
                Text(tr("Select a record"))
                    .font(.title3)
                    .foregroundColor(.secondary)
                Text(tr("Choose a record from the sidebar to view details."))
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
        }
    }

    // MARK: - iPhone list

    @ViewBuilder private var phoneListContent: some View {
        if appState.records.isEmpty {
            emptyState
        } else {
            List {
                ForEach(filteredRecords) { record in
                    NavigationLink(destination: RecordDetailView(record: record)) {
                        RecordRow(record: record)
                    }
                }
                .onDelete { offsets in
                    let ids = offsets.map { filteredRecords[$0].id }
                    ids.forEach { appState.deleteRecord(id: $0) }
                }
            }
            .searchable(text: $searchText, prompt: tr("Search by date, celebrant, parish…"))
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "clock.badge.questionmark")
                .font(.system(size: 64))
                .foregroundColor(.secondary)
            Text(tr("No records yet"))
                .font(.title3)
                .foregroundColor(.secondary)
            Text(tr("Save your first attendance record from the Counter tab."))
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Record Row

struct RecordRow: View {
    let record: AttendanceRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(record.service.isEmpty ? record.shownDate : "\(record.shownDate) · \(record.service)")
                    .font(.headline)
                Spacer()
                Text("\(record.total)")
                    .font(.title3.bold())
                    .foregroundColor(.indigo)
            }
            if !record.celebrant.isEmpty {
                Text(record.celebrant)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            if !record.parish.isEmpty {
                Text(record.parish)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            HStack(spacing: 16) {
                Label("\(record.totalMale) \(tr("Male"))", systemImage: "person.fill")
                    .font(.caption)
                    .foregroundColor(.blue)
                Label("\(record.totalFemale) \(tr("Female"))", systemImage: "person.fill")
                    .font(.caption)
                    .foregroundColor(.pink)
            }
            if let sheet = record.offertory {
                Label("\(tr("Offertory")) \(OffertoryMoney.plain(sheet.totalMinor, sheet.currencyInfo))", systemImage: "banknote")
                    .font(.caption)
                    .foregroundColor(.green)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Record Detail

struct RecordDetailView: View {
    let record: AttendanceRecord
    @State private var shareItems: [Any] = []
    @State private var showingShare = false

    /// The record's offertory sheet as a PDF in the paper form's layout.
    private func shareOffertoryPDF(_ sheet: Offertory) {
        let iso = record.resolvedISODate ?? ""
        let data = OffertoryPDF.data(for: sheet.report(parish: record.parish, isoDate: iso))
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("MTC_Offertory_\(iso.isEmpty ? "sheet" : iso).pdf")
        if (try? data.write(to: url, options: .atomic)) != nil {
            shareItems = [url]
        } else {
            shareItems = [data]
        }
        showingShare = true
    }

    var body: some View {
        List {
            Section(tr("Attendance")) {
                LabeledContent(tr("Date"), value: record.shownDate)
                if !record.service.isEmpty {
                    LabeledContent(tr("Service"), value: record.service)
                }
                LabeledContent(tr("Male"), value: "\(record.totalMale)")
                LabeledContent(tr("Female"), value: "\(record.totalFemale)")
                LabeledContent(tr("Total"), value: "\(record.total)")
            }

            if !record.celebrant.isEmpty || !record.parish.isEmpty ||
               !record.coCelebrants.isEmpty || !record.sermon.isEmpty ||
               !record.scriptureReference.isEmpty {
                Section(tr("Service")) {
                    if !record.parish.isEmpty {
                        LabeledContent(tr("Parish"), value: record.parish)
                    }
                    if !record.celebrant.isEmpty {
                        LabeledContent(tr("Celebrant"), value: record.celebrant)
                    }
                    if !record.coCelebrants.isEmpty {
                        LabeledContent(tr("Co-Celebrants"), value: record.coCelebrants)
                    }
                    if !record.sermon.isEmpty {
                        LabeledContent(tr("Sermon"), value: record.sermon)
                    }
                    if !record.scriptureReference.isEmpty {
                        LabeledContent(tr("Scripture"), value: record.scriptureReference)
                    }
                }
            }

            if !record.rounds.isEmpty {
                Section("\(tr("Rounds")) (\(record.rounds.count))") {
                    ForEach(Array(record.rounds.enumerated()), id: \.element.id) { index, round in
                        HStack {
                            Text(tr("Round {n}", ["n": index + 1]))
                                .foregroundColor(.secondary)
                            Spacer()
                            Text(round.shownCounts)
                                .font(.subheadline.monospacedDigit())
                        }
                    }
                }
            }

            if let sheet = record.offertory {
                Section(tr("Offertory")) {
                    if !sheet.venue.isEmpty {
                        LabeledContent(tr("Venue"), value: sheet.venue)
                    }
                    ForEach(sheet.printedColumns, id: \.rawValue) { column in
                        LabeledContent(sheet.shownTitle(of: column),
                                       value: OffertoryMoney.plain(sheet.total(of: column), sheet.currencyInfo))
                    }
                    LabeledContent(tr("Total offertory"), value: OffertoryMoney.plain(sheet.totalMinor, sheet.currencyInfo))
                    Text(OffertoryMoney.inWords(sheet.totalMinor, sheet.currencyInfo))
                        .font(.footnote)
                        .foregroundColor(.secondary)
                    if sheet.isSigned {
                        Label(tr("Signed"), systemImage: "signature")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                    Button(action: { shareOffertoryPDF(sheet) }) {
                        Label(tr("Offertory PDF"), systemImage: "doc.richtext")
                    }
                }
            }

            if !record.notes.isEmpty {
                Section(tr("Notes")) {
                    Text(record.notes)
                        .foregroundColor(.secondary)
                }
            }

            Section(tr("Share")) {
                Button(action: shareWhatsApp) {
                    Label(tr("Share to WhatsApp"), systemImage: "message.fill")
                        .foregroundColor(.green)
                }
                ShareLink(item: record.shareText) {
                    Label(tr("Share as Text"), systemImage: "square.and.arrow.up")
                        .foregroundColor(.indigo)
                }
            }
        }
        .readableWidth()
        .navigationTitle(record.shownDate)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showingShare) {
            ActivityView(activityItems: shareItems)
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                ShareLink(item: record.shareText) {
                    Image(systemName: "square.and.arrow.up")
                }
            }
        }
    }

    private func shareWhatsApp() {
        let text = record.shareText
        if let encoded = text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
           let url = URL(string: "https://wa.me/?text=\(encoded)") {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - Share text helper

extension AttendanceRecord {
    var shareText: String {
        var lines: [String] = ["\(tr("MTC Attendance")) — \(shownDate)" + (service.isEmpty ? "" : " (\(service))")]
        if !parish.isEmpty { lines.append("\(tr("Parish")): \(parish)") }
        if !celebrant.isEmpty { lines.append("\(tr("Celebrant")): \(celebrant)") }
        if !coCelebrants.isEmpty { lines.append("\(tr("Co-Celebrants")): \(coCelebrants)") }
        if !sermon.isEmpty { lines.append("\(tr("Sermon")): \(sermon)") }
        if !scriptureReference.isEmpty { lines.append("\(tr("Scripture")): \(scriptureReference)") }
        lines.append("\(tr("Male")): \(totalMale)  \(tr("Female")): \(totalFemale)  \(tr("Total")): \(total)")
        if !rounds.isEmpty {
            lines.append("\(tr("Rounds")): \(rounds.count)")
        }
        if !notes.isEmpty { lines.append("\(tr("Notes")): \(notes)") }
        if let sheet = offertory {
            lines.append("")
            lines.append("\(tr("Offertory")):")
            lines.append(contentsOf: sheet.shownSummaryLines)
        }
        return lines.joined(separator: "\n")
    }
}
