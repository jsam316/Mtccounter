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

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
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

                // MARK: Statistics (attendance and offertory)
                StatisticsSections()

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
                    LabeledContent(tr("Version"), value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                    LabeledContent(tr("Platform"), value: "iOS + watchOS + Web")
                    Text(tr("MarThoma Church attendance tracking app for counting service attendees."))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .readableWidth()
            #if DEBUG
            .onAppear {
                guard ScreenshotMode.showOffertoryStats else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                    proxy.scrollTo(StatisticsSections.offertoryID, anchor: .top)
                }
            }
            #endif
            }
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
                .foregroundColor: UIColor.black
            ]
            let subAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 12),
                .foregroundColor: UIColor.darkGray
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
