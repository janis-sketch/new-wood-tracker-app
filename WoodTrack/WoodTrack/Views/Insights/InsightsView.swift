import SwiftUI
import SwiftData
import Charts

struct InsightsView: View {
    @Query(sort: \WoodPile.createdAt) private var piles: [WoodPile]
    @AppStorage("selectedPileID") private var selectedPileIDString: String = ""
    @AppStorage(SettingsKey.householdSize) private var householdSize: Int = 2
    @AppStorage(SettingsKey.currency) private var currency: String = "EUR"
    @AppStorage(SettingsKey.heatingSeasonStartMonth) private var seasonStartMonth: Int = 10

    private var selectedPile: WoodPile? {
        if let id = UUID(uuidString: selectedPileIDString),
           let pile = piles.first(where: { $0.id == id }) { return pile }
        return piles.first
    }

    var body: some View {
        NavigationStack {
            Group {
                if let pile = selectedPile, !pile.snapshots.isEmpty {
                    content(pile: pile)
                } else {
                    emptyState
                }
            }
            .navigationTitle("Insights")
        }
    }

    private func content(pile: WoodPile) -> some View {
        let snapshots = pile.sortedSnapshots
        let burnSeries = BurnRateCalculator.dailyBurnSeries(snapshots: snapshots)
        let monthlyTotals = BurnRateCalculator.monthlyBurnTotals(snapshots: snapshots)
        let totalBurned = monthlyTotals.reduce(0) { $0 + $1.logsConsumed }
        let woodType = pile.woodType
        let kWh = BurnRateCalculator.kWhEquivalent(logsCount: totalBurned, woodType: woodType)
        let co2Saved = BurnRateCalculator.co2SavedVsGas(logsCount: totalBurned, woodType: woodType)
        let hasCertified = pile.deliveries.contains { $0.certifiedSustainable }
        let seasonStart = seasonStartDate

        return ScrollView {
            VStack(spacing: 20) {
                co2Section(totalBurned: totalBurned, kWh: kWh, co2Saved: co2Saved, hasCertified: hasCertified, woodType: woodType)
                burnRateChartSection(series: burnSeries)
                monthlyChartSection(monthly: monthlyTotals)
                seasonSummarySection(snapshots: snapshots, totalBurned: totalBurned, kWh: kWh, currency: currency, pile: pile, seasonStart: seasonStart)
                householdBenchmarkSection(totalBurned: totalBurned)
            }
            .padding()
        }
    }

    // MARK: - CO2 Section

    private func co2Section(totalBurned: Int, kWh: Double, co2Saved: Double, hasCertified: Bool, woodType: WoodType?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Carbon Footprint", systemImage: "leaf.fill")
                .font(.headline)
                .foregroundColor(.green)

            // Educational card
            HStack(spacing: 12) {
                Image(systemName: "arrow.3.trianglepath")
                    .font(.title2)
                    .foregroundColor(.green)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Wood is lifecycle-neutral")
                        .fontWeight(.semibold)
                    Text("Trees re-absorb the CO₂ released when burning, making wood a renewable, carbon-neutral fuel when sourced sustainably.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding()
            .background(Color.green.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                InsightCard(
                    icon: "cloud.fill",
                    iconColor: .blue,
                    label: "CO₂ saved vs. gas",
                    value: "\(Int(co2Saved)) kg"
                )
                InsightCard(
                    icon: "bolt.fill",
                    iconColor: .yellow,
                    label: "kWh equivalent",
                    value: "\(Int(kWh)) kWh"
                )
                InsightCard(
                    icon: "tree.fill",
                    iconColor: .green,
                    label: "Trees equivalent",
                    value: String(format: "%.1f", BurnRateCalculator.treesEquivalent(logsCount: totalBurned))
                )
                if hasCertified {
                    InsightCard(
                        icon: "checkmark.seal.fill",
                        iconColor: .green,
                        label: "Sustainably sourced",
                        value: "Certified"
                    )
                }
            }
        }
        .padding()
        .background(.secondarySystemBackground, in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Burn Rate Line Chart

    private func burnRateChartSection(series: [(date: Date, logsPerDay: Double)]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Burn Rate (logs/day)")
                .font(.headline)

            if series.isEmpty {
                Text("Need at least 2 snapshots to plot burn rate")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else {
                Chart(series, id: \.date) { point in
                    LineMark(
                        x: .value("Date", point.date),
                        y: .value("Logs/day", point.logsPerDay)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Color.orange.gradient)

                    AreaMark(
                        x: .value("Date", point.date),
                        y: .value("Logs/day", point.logsPerDay)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Color.orange.opacity(0.15).gradient)
                }
                .frame(height: 160)
                .chartXAxis {
                    AxisMarks(values: .stride(by: .week)) {
                        AxisGridLine()
                        AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                    }
                }
                .chartYAxis {
                    AxisMarks { AxisValueLabel() }
                }
            }
        }
        .padding()
        .background(.secondarySystemBackground, in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Monthly Bar Chart

    private func monthlyChartSection(monthly: [(month: Date, logsConsumed: Int)]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Monthly Burn")
                .font(.headline)

            if monthly.isEmpty {
                Text("Not enough data for monthly breakdown")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 100)
            } else {
                // Year-over-year: group by year
                let years = Set(monthly.map { Calendar.current.component(.year, from: $0.month) }).sorted()
                let showYoY = years.count > 1

                Chart(monthly, id: \.month) { point in
                    BarMark(
                        x: .value("Month", point.month, unit: .month),
                        y: .value("Logs", point.logsConsumed)
                    )
                    .foregroundStyle(
                        showYoY
                            ? .linearGradient(colors: yearColor(for: point.month, years: years), startPoint: .bottom, endPoint: .top)
                            : .linearGradient(colors: [.orange.opacity(0.7), .orange], startPoint: .bottom, endPoint: .top)
                    )
                    .cornerRadius(4)
                }
                .frame(height: 180)
                .chartXAxis {
                    AxisMarks(values: .stride(by: .month)) {
                        AxisValueLabel(format: .dateTime.month(.abbreviated))
                    }
                }
                .chartYAxis {
                    AxisMarks { AxisValueLabel() }
                }

                if showYoY {
                    yearLegend(years: years)
                }
            }
        }
        .padding()
        .background(.secondarySystemBackground, in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Season Summary

    private func seasonSummarySection(snapshots: [Snapshot], totalBurned: Int, kWh: Double, currency: String, pile: WoodPile, seasonStart: Date) -> some View {
        let seasonCost = BurnRateCalculator.seasonCost(deliveries: pile.deliveries, seasonStart: seasonStart)
        let coldestWeekRate = coldestWeek(snapshots: snapshots)

        return VStack(alignment: .leading, spacing: 12) {
            Text("Season Summary")
                .font(.headline)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                InsightCard(icon: "flame.fill", iconColor: .orange, label: "Total Burned", value: "\(totalBurned) logs")
                InsightCard(icon: "bolt.fill", iconColor: .yellow, label: "kWh Produced", value: "\(Int(kWh)) kWh")
                if seasonCost > 0 {
                    InsightCard(icon: "eurosign.circle.fill", iconColor: .green, label: "Season Cost", value: "\(currency) \(Int(seasonCost))")
                }
                if let rate = coldestWeekRate {
                    InsightCard(icon: "snowflake", iconColor: .cyan, label: "Coldest Week", value: "\(Int(rate.rounded())) logs/day")
                }
            }
        }
        .padding()
        .background(.secondarySystemBackground, in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Household Benchmark

    private func householdBenchmarkSection(totalBurned: Int) -> some View {
        // Published avg: NL household (3 persons) ≈ 1500 logs/season
        let avgPerPerson = 500
        let expectedForHousehold = householdSize * avgPerPerson
        let ratio = expectedForHousehold > 0 ? Double(totalBurned) / Double(expectedForHousehold) : 1.0
        let pct = Int((ratio - 1.0) * 100)
        let above = pct > 0

        return VStack(alignment: .leading, spacing: 12) {
            Text("Household Benchmark")
                .font(.headline)

            HStack {
                Image(systemName: "person.3.fill")
                    .foregroundColor(.accentColor)
                VStack(alignment: .leading, spacing: 4) {
                    Text("vs. \(householdSize)-person average")
                        .font(.subheadline)
                        .fontWeight(.medium)
                    if totalBurned == 0 {
                        Text("No data yet")
                            .foregroundColor(.secondary)
                    } else {
                        Text(above
                             ? "You burn ~\(pct)% more than average"
                             : "You burn ~\(abs(pct))% less than average")
                            .foregroundColor(above ? .orange : .green)
                    }
                    Text("Based on \(expectedForHousehold) logs/season avg for \(householdSize) persons (Netherlands)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding()
            .background(.secondarySystemBackground, in: RoundedRectangle(cornerRadius: 12))

            // Progress bar
            if totalBurned > 0 {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color(.systemGray5))
                            .frame(height: 8)
                        RoundedRectangle(cornerRadius: 4)
                            .fill(above ? Color.orange : Color.green)
                            .frame(width: min(geo.size.width * CGFloat(min(ratio, 2.0) / 2.0), geo.size.width), height: 8)
                    }
                }
                .frame(height: 8)
                .padding(.horizontal, 4)
            }
        }
        .padding()
        .background(.secondarySystemBackground, in: RoundedRectangle(cornerRadius: 16))
    }

    // MARK: - Helpers

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "chart.bar.xaxis")
                .font(.system(size: 56))
                .foregroundColor(.secondary)
            Text("No data yet")
                .font(.title3)
                .fontWeight(.medium)
            Text("Take a few snapshots to see burn rate trends and CO₂ insights")
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }

    private var seasonStartDate: Date {
        var comps = Calendar.current.dateComponents([.year], from: .now)
        comps.month = seasonStartMonth; comps.day = 1
        return Calendar.current.date(from: comps) ?? .now
    }

    private func coldestWeek(snapshots: [Snapshot]) -> Double? {
        BurnRateCalculator.dailyBurnSeries(snapshots: snapshots).max(by: { $0.logsPerDay < $1.logsPerDay })?.logsPerDay
    }

    private func yearColor(for date: Date, years: [Int]) -> [Color] {
        let year = Calendar.current.component(.year, from: date)
        let idx = years.firstIndex(of: year) ?? 0
        let palette: [[Color]] = [
            [.orange.opacity(0.7), .orange],
            [.blue.opacity(0.7), .blue],
            [.purple.opacity(0.7), .purple],
        ]
        return palette[idx % palette.count]
    }

    private func yearLegend(years: [Int]) -> some View {
        HStack(spacing: 16) {
            ForEach(Array(years.enumerated()), id: \.element) { idx, year in
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(idx == 0 ? Color.orange : (idx == 1 ? Color.blue : Color.purple))
                        .frame(width: 12, height: 12)
                    Text(String(year))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
    }
}

// MARK: - Reusable insight card

struct InsightCard: View {
    let icon: String
    let iconColor: Color
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundColor(iconColor)
                .font(.title3)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(value)
                    .font(.subheadline)
                    .fontWeight(.semibold)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }
}
