import SwiftUI

/// The statistics at the top of Settings: attendance and offertory for a
/// month, a year or all time, for one parish or all, compared with earlier
/// periods. The figures are worked out in Models/Statistics.swift.
struct StatisticsSections: View {
    @EnvironmentObject var appState: AppState
    @State private var period = StatisticsSections.firstPeriod
    @State private var currency = ""
    /// The parish last picked; "" for all parishes.
    @AppStorage("mtc_stats_parish") private var savedParish = ""

    /// Scroll target of the offertory statistics.
    static let offertoryID = "offertoryStatistics"

    private static var firstPeriod: StatisticsPeriod {
        #if DEBUG
        if let sample = ScreenshotMode.statisticsPeriod { return sample }
        #endif
        return .current(.month)
    }

    var body: some View {
        let records = appState.datedRecords
        let parishes = Statistics.parishes(in: records)
        let parish = parishes.contains(savedParish) ? savedParish : ""
        let stats = Statistics(records, period: period, parish: parish, currency: currency)

        Section("Statistics") {
            if records.isEmpty {
                Text("No saved services yet.")
                    .foregroundColor(.secondary)
            } else {
                periodPicker
                if period != .all { periodStepper }
                if parishes.count > 1 {
                    Picker("Parish", selection: Binding(get: { parish }, set: { savedParish = $0 })) {
                        Text("All parishes").tag("")
                        ForEach(parishes, id: \.self) { Text($0).tag($0) }
                    }
                }
                attendanceRows(stats)
            }
        }

        // Shown once offertories are being recorded at all.
        if records.contains(where: { $0.record.offertory != nil }) && stats.attendance.services > 0 {
            Section {
                if let figures = stats.offertory {
                    offertoryRows(figures, currencies: stats.currencies)
                } else {
                    Text("No offertory recorded in this period.")
                        .foregroundColor(.secondary)
                }
            } header: {
                Text("Offertory statistics")
                    .id(StatisticsSections.offertoryID)
            } footer: {
                Text("Amounts in different currencies are never added together.")
            }
        }
    }

    // MARK: - Choices

    private var periodPicker: some View {
        Picker("Period", selection: Binding(get: { period.kind }, set: { period = .current($0) })) {
            Text("Month").tag(StatisticsPeriod.Kind.month)
            Text("Year").tag(StatisticsPeriod.Kind.year)
            Text("All time").tag(StatisticsPeriod.Kind.all)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    private var periodStepper: some View {
        HStack {
            stepButton("chevron.left", period.kind == .month ? "Previous month" : "Previous year", by: -1)
            Spacer()
            Text(period.label())
                .font(.headline)
            Spacer()
            stepButton("chevron.right", period.kind == .month ? "Next month" : "Next year", by: 1)
        }
    }

    private func stepButton(_ image: String, _ label: String, by delta: Int) -> some View {
        Button { period = period.shifted(by: delta) } label: {
            Image(systemName: image)
                .frame(width: 44, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)   // so only the arrow reacts, not the whole row
        .accessibilityLabel(label)
    }

    // MARK: - Figures

    @ViewBuilder
    private func attendanceRows(_ stats: Statistics) -> some View {
        let a = stats.attendance
        if let highest = a.highest, let lowest = a.lowest {
            LabeledContent("Total Services", value: "\(a.services)")
            LabeledContent("Total Attendees", value: "\(a.total)")
            LabeledContent("Total Male", value: "\(a.male)")
            LabeledContent("Total Female", value: "\(a.female)")
            LabeledContent("Average Attendance", value: "\(a.average)")
            changeRows(stats.attendanceChanges)
            LabeledContent("Highest Service", value: "\(highest.record.total) on \(highest.record.date)")
            LabeledContent("Lowest Service", value: "\(lowest.record.total) on \(lowest.record.date)")
        } else {
            Text("No records in this period.")
                .foregroundColor(.secondary)
        }
    }

    @ViewBuilder
    private func offertoryRows(_ figures: Statistics.OffertoryFigures, currencies: [String]) -> some View {
        let s = figures.summary
        let info = OffertoryCurrency.find(s.currency) ?? OffertoryCurrency.fallback
        if currencies.count > 1 {
            Picker("Currency", selection: Binding(get: { s.currency }, set: { currency = $0 })) {
                ForEach(currencies, id: \.self) { Text($0).tag($0) }
            }
        }
        LabeledContent("Total offertory", value: OffertoryMoney.plain(s.total, info))
        LabeledContent("Services with offertory", value: "\(s.services)")
        LabeledContent("Average per service", value: OffertoryMoney.plain(s.average, info))
        changeRows(figures.changes)
        LabeledContent("Highest", value: dated(OffertoryMoney.plain(s.highest, info), figures.highestDate))
        LabeledContent("Lowest", value: dated(OffertoryMoney.plain(s.lowest, info), figures.lowestDate))
        ForEach(s.columnsShown, id: \.rawValue) { column in
            LabeledContent(column.title,
                           value: "\(OffertoryMoney.plain(s.columns[column] ?? 0, info)) (\(s.share(of: column))%)")
        }
    }

    /// "Average vs Oct   ▲ 12%", one row per earlier period with figures.
    private func changeRows(_ changes: [Statistics.Change]) -> some View {
        ForEach(changes, id: \.comparison.period.prefix) { change in
            let percent = change.percent
            LabeledContent("Average vs \(change.comparison.label())") {
                Text("\(percent > 0 ? "▲" : percent < 0 ? "▼" : "=") \(abs(percent))%")
                    .foregroundColor(percent > 0 ? .green : percent < 0 ? .red : .secondary)
                    .accessibilityLabel(percent > 0 ? "Up \(percent) percent"
                                        : percent < 0 ? "Down \(-percent) percent" : "No change")
            }
        }
    }

    /// "KWD 222.200 on Nov 10, 2026".
    private func dated(_ amount: String, _ iso: String) -> String {
        guard let date = Lectionary.date(fromISO: iso) else { return amount }
        return "\(amount) on \(date.formatted(date: .abbreviated, time: .omitted))"
    }
}
