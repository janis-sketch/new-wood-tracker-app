import SwiftUI
import SwiftData

struct HomeView: View {
    @Query(sort: \WoodPile.createdAt) private var piles: [WoodPile]
    @AppStorage("selectedPileID") private var selectedPileIDString: String = ""
    @AppStorage("coldSnapThreshold") private var coldSnapThreshold: Double = 2.0
    @AppStorage("lowStockThreshold") private var lowStockThreshold: Int = 14
    @AppStorage("heatingSeasonStartMonth") private var seasonStartMonth: Int = 10
    @AppStorage("currency") private var currency: String = "EUR"
    @EnvironmentObject var store: StoreKitManager
    @StateObject private var weatherService = WeatherService()
    @State private var showCamera = false
    @State private var savedSnapshot: Snapshot?

    private var selectedPile: WoodPile? {
        if let id = UUID(uuidString: selectedPileIDString),
           let pile = piles.first(where: { $0.id == id }) {
            return pile
        }
        return piles.first
    }

    private var seasonStart: Date {
        var comps = Calendar.current.dateComponents([.year], from: .now)
        comps.month = seasonStartMonth
        comps.day = 1
        return Calendar.current.date(from: comps) ?? .now
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if piles.count > 1 {
                        pileSelector
                    }

                    if let pile = selectedPile {
                        if pile.snapshots.isEmpty {
                            emptyStateView(pile: pile)
                        } else {
                            dashboardContent(pile: pile)
                        }
                    } else {
                        emptyStateNoPiles
                    }
                }
                .padding()
            }
            .navigationTitle("WoodTrack")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if store.isPro {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button(action: { showCamera = true }) {
                            Image(systemName: "camera.fill")
                        }
                    }
                }
            }
            .fullScreenCover(isPresented: $showCamera) {
                if let pile = selectedPile {
                    CameraView(pile: pile, onSnapshotSaved: { snap in
                        savedSnapshot = snap
                    })
                }
            }
        }
    }

    // MARK: - Pile selector
    private var pileSelector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(piles) { pile in
                    Button(action: { selectedPileIDString = pile.id.uuidString }) {
                        Text(pile.name)
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(
                                selectedPile?.id == pile.id
                                    ? Color.accentColor
                                    : Color.secondarySystemBackground,
                                in: Capsule()
                            )
                            .foregroundColor(
                                selectedPile?.id == pile.id ? .white : .primary
                            )
                    }
                }
            }
        }
    }

    // MARK: - Dashboard content
    @ViewBuilder
    private func dashboardContent(pile: WoodPile) -> some View {
        let snapshots = pile.sortedSnapshots
        let currentCount = pile.currentLogCount
        let burnRate = BurnRateCalculator.burnRate(snapshots: snapshots)
        let daysLeft = burnRate.flatMap { BurnRateCalculator.daysRemaining(currentCount: currentCount, burnRate: $0) }
        let emptyDate = burnRate.flatMap { BurnRateCalculator.projectedEmptyDate(currentCount: currentCount, burnRate: $0) }
        let seasonCost = BurnRateCalculator.seasonCost(deliveries: pile.deliveries, seasonStart: seasonStart)

        // Cold snap warning
        if store.isPro,
           let forecast = weatherService.forecast,
           let minTemp = forecast.prefix(3).map({ $0.lowTemperature.value }).min(),
           let days = daysLeft,
           minTemp < coldSnapThreshold && days < 21 {
            coldSnapBanner(temp: minTemp, daysLeft: days)
        }

        // Log count hero card
        HeroCountCard(
            count: currentCount,
            burnRateText: burnRate.map { "~\(Int($0.rounded())) logs/day this week" },
            daysLeft: daysLeft,
            emptyDate: emptyDate
        )

        // Cost card (Pro)
        if store.isPro && seasonCost > 0 {
            CostSummaryCard(cost: seasonCost, currency: currency)
        }

        // Weather strip (Pro)
        if store.isPro {
            WeatherStripView(weatherService: weatherService)
        }

        // CTA
        Button(action: { showCamera = true }) {
            Label("Take a New Snapshot", systemImage: "camera.fill")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 14))
                .foregroundColor(.white)
        }
    }

    // MARK: - Empty state
    private func emptyStateView(pile: WoodPile) -> some View {
        VStack(spacing: 24) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 64))
                .foregroundColor(.secondary)
            Text("No snapshots yet")
                .font(.title2)
                .fontWeight(.semibold)
            Text("Photograph your stacked firewood pile and let AI count the logs for you.")
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
            Button(action: { showCamera = true }) {
                Label("Take First Snapshot", systemImage: "camera.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 14))
                    .foregroundColor(.white)
            }
        }
        .padding(.vertical, 40)
    }

    private var emptyStateNoPiles: some View {
        VStack(spacing: 16) {
            Image(systemName: "plus.circle")
                .font(.system(size: 56))
                .foregroundColor(.secondary)
            Text("Add your first woodpile in Settings")
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 40)
    }

    private func coldSnapBanner(temp: Double, daysLeft: Int) -> some View {
        HStack {
            Image(systemName: "thermometer.snowflake")
                .foregroundColor(.cyan)
            VStack(alignment: .leading) {
                Text("Cold snap incoming")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                Text("Forecast drops to \(Int(temp))°C — only \(daysLeft) days of wood left")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
        .padding(12)
        .background(Color.cyan.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Sub-components

struct HeroCountCard: View {
    let count: Int
    let burnRateText: String?
    let daysLeft: Int?
    let emptyDate: Date?

    var body: some View {
        VStack(spacing: 8) {
            Text("Current Log Count")
                .font(.subheadline)
                .foregroundColor(.secondary)
            Text("\(count)")
                .font(.system(size: 80, weight: .bold, design: .rounded))
                .contentTransition(.numericText())

            if let burnRateText {
                Text(burnRateText)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            if let daysLeft {
                HStack(spacing: 4) {
                    Image(systemName: "calendar")
                    Text("~\(daysLeft) days remaining")
                        .fontWeight(.semibold)
                }
                .foregroundColor(daysLeft < 14 ? .orange : .primary)
            }

            if let emptyDate {
                let formatted = emptyDate.formatted(.dateTime.month(.wide).day())
                Text("Runs out around \(formatted)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(.secondarySystemBackground, in: RoundedRectangle(cornerRadius: 18))
    }
}

struct CostSummaryCard: View {
    let cost: Double
    let currency: String

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Season Cost")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text("\(currency) \(cost, format: .number.precision(.fractionLength(0...2)))")
                    .font(.title3)
                    .fontWeight(.semibold)
            }
            Spacer()
            Image(systemName: "eurosign.circle.fill")
                .font(.largeTitle)
                .foregroundColor(.accentColor)
        }
        .padding()
        .background(.secondarySystemBackground, in: RoundedRectangle(cornerRadius: 16))
    }
}

struct WeatherStripView: View {
    @ObservedObject var weatherService: WeatherService

    var body: some View {
        Group {
            switch weatherService.state {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 60)
                    .background(.secondarySystemBackground, in: RoundedRectangle(cornerRadius: 16))
            case .loaded(let days):
                HStack(spacing: 0) {
                    ForEach(Array(days.prefix(4).enumerated()), id: \.offset) { idx, day in
                        DayWeatherCell(day: day, isToday: idx == 0)
                        if idx < 3 { Divider().frame(height: 40) }
                    }
                }
                .padding(12)
                .background(.secondarySystemBackground, in: RoundedRectangle(cornerRadius: 16))
            case .unavailable:
                EmptyView()
            case .idle:
                EmptyView()
            }
        }
        .task { await weatherService.fetchIfNeeded() }
    }
}

struct DayWeatherCell: View {
    let day: DayForecast
    let isToday: Bool

    var body: some View {
        VStack(spacing: 4) {
            Text(isToday ? "Today" : day.date.formatted(.dateTime.weekday(.abbreviated)))
                .font(.caption2)
                .foregroundColor(.secondary)
            Image(systemName: day.symbolName)
                .font(.title3)
            Text("\(Int(day.highTemp))°")
                .font(.caption)
                .fontWeight(.semibold)
            Text("\(Int(day.lowTemp))°")
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
