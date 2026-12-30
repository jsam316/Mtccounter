import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject var appState: AppState
    @State private var showingClearConfirm = false
    @State private var showingExportSheet = false
    @State private var exportItems: [Any] = []
    @State private var showingManageCelebrants = false
    @State private var showingManageParishes = false
    @State private var showingImporter = false
    @State private var backupMessage: String?

    private var totalAttendees: Int {
        appState.records.reduce(0) { $0 + $1.total }
    }
    private var avgAttendance: Int {
        appState.records.isEmpty ? 0 : totalAttendees / appState.records.count
    }
    private var highestRecord: AttendanceRecord? {
        appState.records.max(by: { $0.total < $1.total })
    }
    private var totalMale: Int { appState.records.reduce(0) { $0 + $1.totalMale } }
    private var totalFemale: Int { appState.records.reduce(0) { $0 + $1.totalFemale } }

    // Offertory statistics
    @State private var offertoryCurrency = ""
    private var offertoryCurrencies: [String] {
        OffertorySummary.currencies(in: appState.offertorySheets).map { $0.code }
    }
    /// The currency on show: the one picked, else the most used.
    private var shownCurrency: String {
        offertoryCurrencies.contains(offertoryCurrency) ? offertoryCurrency : (offertoryCurrencies.first ?? "")
    }
    private var offertoryStats: OffertorySummary {
        OffertorySummary.summarize(appState.offertorySheets, currency: shownCurrency)
    }
    private func money(_ minor: Int) -> String {
        OffertoryMoney.plain(minor, OffertoryCurrency.find(shownCurrency) ?? OffertoryCurrency.fallback)
    }
    /// "KWD 254.700 (60%)": a column's amount and its share of the total.
    private func share(of column: OffertoryColumn) -> String {
        let amount = offertoryStats.columns[column] ?? 0
        let total = offertoryStats.total
        let percent = total > 0 ? Int((Double(amount) / Double(total) * 100).rounded()) : 0
        return "\(money(amount)) (\(percent)%)"
    }

    var body: some View {
        NavigationStack {
            Form {
                // MARK: Language (first, and named in both languages, so it can be found in either)
                Section("Language · ഭാഷ") {
                    Picker(tr("Language"), selection: $appState.language) {
                        ForEach(AppLanguage.allCases, id: \.self) { language in
                            Text(language.name).tag(language)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                // MARK: Statistics
                Section(tr("Statistics")) {
                    LabeledContent(tr("Total Services"), value: "\(appState.records.count)")
                    if !appState.records.isEmpty {
                        LabeledContent(tr("Total Attendees"), value: "\(totalAttendees)")
                        LabeledContent(tr("Average Attendance"), value: "\(avgAttendance)")
                        LabeledContent(tr("Total Male"), value: "\(totalMale)")
                        LabeledContent(tr("Total Female"), value: "\(totalFemale)")
                        if let high = highestRecord {
                            LabeledContent(tr("Highest Service"), value: tr("{n} on {date}", ["n": high.total, "date": high.shownDate]))
                        }
                    }
                }

                // MARK: Offertory statistics (one currency at a time)
                if !offertoryCurrencies.isEmpty {
                    Section {
                        if offertoryCurrencies.count > 1 {
                            Picker(tr("Currency"), selection: Binding(get: { shownCurrency }, set: { offertoryCurrency = $0 })) {
                                ForEach(offertoryCurrencies, id: \.self) { code in
                                    Text(code).tag(code)
                                }
                            }
                        }
                        LabeledContent(tr("Total offertory"), value: money(offertoryStats.total))
                        LabeledContent(tr("Services with offertory"), value: "\(offertoryStats.services)")
                        LabeledContent(tr("Average per service"), value: money(offertoryStats.average))
                        LabeledContent(tr("Highest"), value: money(offertoryStats.highest))
                        LabeledContent(tr("Lowest"), value: money(offertoryStats.lowest))
                        ForEach(offertoryStats.columnsShown, id: \.rawValue) { column in
                            LabeledContent(tr(column.title), value: share(of: column))
                        }
                    } header: {
                        Text(tr("Offertory statistics"))
                    } footer: {
                        Text(tr("Amounts in different currencies are never added together."))
                    }
                }

                // MARK: Manage People & Parishes
                Section(tr("Manage")) {
                    Button(action: { showingManageCelebrants = true }) {
                        Label("\(tr("Manage Celebrants")) (\(appState.celebrants.count))",
                              systemImage: "person.badge.plus")
                    }
                    .foregroundColor(.primary)

                    Button(action: { showingManageParishes = true }) {
                        Label("\(tr("Manage Parishes")) (\(appState.parishes.count))",
                              systemImage: "building.2")
                    }
                    .foregroundColor(.primary)
                }

                // MARK: Export
                Section(tr("Export")) {
                    Button(action: exportCSV) {
                        Label(tr("Export as CSV"), systemImage: "tablecells")
                    }
                    .disabled(appState.records.isEmpty)

                    Button(action: exportPDF) {
                        Label(tr("Export as PDF"), systemImage: "doc.richtext")
                    }
                    .disabled(appState.records.isEmpty)
                }

                // MARK: Backup (same file format as the web app)
                Section {
                    Button(action: exportBackup) {
                        Label(tr("Export Backup"), systemImage: "square.and.arrow.up.on.square")
                    }
                    .disabled(appState.records.isEmpty)

                    Button(action: { showingImporter = true }) {
                        Label(tr("Import Backup"), systemImage: "square.and.arrow.down.on.square")
                    }
                } header: {
                    Text(tr("Backup"))
                } footer: {
                    Text(tr("Backups use the same file as the web app, so you can move records between the iPhone and the web app (which also backs up to Google Drive). Importing merges: records are matched by date and service, the newer one wins, and nothing is deleted."))
                }

                // MARK: Data Management
                Section(tr("Data Management")) {
                    Button(role: .destructive, action: { showingClearConfirm = true }) {
                        Label(tr("Clear All Records"), systemImage: "trash")
                    }
                    .disabled(appState.records.isEmpty)
                }

                // MARK: About
                Section(tr("About")) {
                    LabeledContent(tr("App"), value: tr("MTC Counter"))
                    LabeledContent(tr("Version"), value: "2.0")
                    LabeledContent(tr("Platform"), value: "iOS + watchOS + Web")
                    Text(tr("MarThoma Church attendance tracking app for counting service attendees."))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .readableWidth()
            .navigationTitle(tr("Settings"))
            .confirmationDialog(
                tr("Clear all records?"),
                isPresented: $showingClearConfirm,
                titleVisibility: .visible
            ) {
                Button(tr("Clear All Records"), role: .destructive) {
                    appState.clearAllRecords()
                }
                Button(tr("Cancel"), role: .cancel) {}
            } message: {
                Text(tr("This will permanently delete all {n} saved attendance records.", ["n": appState.records.count]))
            }
            .sheet(isPresented: $showingExportSheet) {
                ActivityView(activityItems: exportItems)
            }
            .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.json]) { result in
                importBackup(result)
            }
            .alert(tr("Backup"), isPresented: Binding(get: { backupMessage != nil }, set: { if !$0 { backupMessage = nil } })) {
                Button(tr("OK"), role: .cancel) {}
            } message: {
                Text(backupMessage ?? "")
            }
            .sheet(isPresented: $showingManageCelebrants) {
                ManageListView(title: tr("Manage Celebrants"),
                               items: appState.celebrants,
                               onAdd: { appState.addCelebrant($0) },
                               onDelete: { appState.deleteCelebrant($0) })
            }
            .sheet(isPresented: $showingManageParishes) {
                ManageListView(title: tr("Manage Parishes"),
                               items: appState.parishes,
                               onAdd: { appState.addParish($0) },
                               onDelete: { appState.deleteParish($0) })
            }
        }
    }

    // MARK: - Backup

    private func exportBackup() {
        do {
            let data = try appState.exportBackup()
            let f = DateFormatter()
            f.dateFormat = "yyyy-MM-dd"
            f.locale = Locale(identifier: "en_US_POSIX")
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("MTC_Backup_\(f.string(from: Date())).json")
            try data.write(to: url, options: .atomic)
            exportItems = [url]
            showingExportSheet = true
        } catch {
            backupMessage = tr("The backup couldn't be created: {error}", ["error": error.localizedDescription])
        }
    }

    private func importBackup(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let changed = try appState.importBackup(try Data(contentsOf: url))
            backupMessage = changed == 0
                ? tr("Nothing new: everything in this backup is already here.")
                : changed == 1 ? tr("Merged 1 record from the backup.")
                : tr("Merged {n} records from the backup.", ["n": changed])
        } catch BackupError.tooLarge {
            backupMessage = tr("That file is too large to be an MTC Counter backup.")
        } catch BackupError.notAnMtcBackup {
            backupMessage = tr("That file isn't an MTC Counter backup.")
        } catch {
            backupMessage = tr("The backup couldn't be read: {error}", ["error": error.localizedDescription])
        }
    }

    // MARK: - CSV Export

    private func exportCSV() {
        exportItems = [appState.exportCSV()]
        showingExportSheet = true
    }

    // MARK: - PDF Export

    private func exportPDF() {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842))
        let data = renderer.pdfData { ctx in
            ctx.beginPage()
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 18),
                .foregroundColor: UIColor.label
            ]
            let subAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 12),
                .foregroundColor: UIColor.secondaryLabel
            ]
            var y: CGFloat = 40
            let left: CGFloat = 40

            "MTC Counter — Attendance Export".draw(at: CGPoint(x: left, y: y), withAttributes: attrs)
            y += 30

            for record in appState.records {
                if y > 780 {
                    ctx.beginPage()
                    y = 40
                }
                var line = "\(record.date)  |  M:\(record.totalMale)  F:\(record.totalFemale)  T:\(record.total)"
                if let sheet = record.offertory {
                    line += "  |  Offertory: \(OffertoryMoney.plain(sheet.totalMinor, sheet.currencyInfo))"
                }
                line.draw(at: CGPoint(x: left, y: y), withAttributes: subAttrs)
                y += 18
                if !record.celebrant.isEmpty {
                    "  Celebrant: \(record.celebrant)".draw(at: CGPoint(x: left + 16, y: y), withAttributes: subAttrs)
                    y += 16
                }
            }
        }
        exportItems = [data]
        showingExportSheet = true
    }
}

// MARK: - UIActivityViewController wrapper

struct ActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
