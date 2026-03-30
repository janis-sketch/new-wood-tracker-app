import SwiftUI
import SwiftData

struct CostsView: View {
    @Query(sort: \WoodPile.createdAt) private var piles: [WoodPile]
    @AppStorage("selectedPileID") private var selectedPileIDString: String = ""
    @AppStorage("heatingSeasonStartMonth") private var seasonStartMonth: Int = 10
    @AppStorage("currency") private var currency: String = "EUR"
    @AppStorage("gasPricePerKWh") private var gasPricePerKWh: Double = 0.11
    @AppStorage("electricityPricePerKWh") private var electricityPricePerKWh: Double = 0.25
    @State private var showAddDelivery = false

    private var selectedPile: WoodPile? {
        if let id = UUID(uuidString: selectedPileIDString),
           let pile = piles.first(where: { $0.id == id }) { return pile }
        return piles.first
    }

    private var seasonStart: Date {
        var comps = Calendar.current.dateComponents([.year], from: .now)
        comps.month = seasonStartMonth; comps.day = 1
        return Calendar.current.date(from: comps) ?? .now
    }

    var body: some View {
        NavigationStack {
            Group {
                if let pile = selectedPile {
                    content(pile: pile)
                } else {
                    Text("No piles configured").foregroundColor(.secondary)
                }
            }
            .navigationTitle("Costs & Deliveries")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button(action: { showAddDelivery = true }) {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showAddDelivery) {
                if let pile = selectedPile {
                    AddDeliveryView(pile: pile)
                }
            }
        }
    }

    private func content(pile: WoodPile) -> some View {
        let deliveries = pile.deliveries.sorted { $0.date > $1.date }
        let seasonCost = BurnRateCalculator.seasonCost(deliveries: deliveries, seasonStart: seasonStart)
        let avgCostPerLog = BurnRateCalculator.avgCostPerLog(deliveries: deliveries)
        let burnRate = BurnRateCalculator.burnRate(snapshots: pile.sortedSnapshots)
        let costPerDay = burnRate.flatMap { rate -> Double? in
            guard let cpLog = avgCostPerLog else { return nil }
            return rate * cpLog
        }
        let kWhEq = BurnRateCalculator.kWhEquivalent(logsCount: pile.currentLogCount, woodType: pile.woodType)
        let woodPricePerKWh: Double? = {
            guard let cpLog = avgCostPerLog, let wt = pile.woodType, wt.avgKgPerLog > 0, wt.heatValueKWhPerKg > 0 else { return nil }
            return cpLog / (wt.avgKgPerLog * wt.heatValueKWhPerKg)
        }()

        return ScrollView {
            VStack(spacing: 16) {
                // Summary cards grid
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    CostCard(label: "Season Total", value: "\(currency) \(seasonCost.formatted(.number.precision(.fractionLength(0...2))))")
                    CostCard(label: "Avg Cost/Log", value: avgCostPerLog.map { "\(currency) \($0.formatted(.number.precision(.fractionLength(2...2))))" } ?? "—")
                    CostCard(label: "Cost/Day", value: costPerDay.map { "\(currency) \($0.formatted(.number.precision(.fractionLength(2...2))))" } ?? "—")
                    CostCard(label: "Cost/Week", value: costPerDay.map { "\(currency) \(($0 * 7).formatted(.number.precision(.fractionLength(2...2))))" } ?? "—")
                }
                .padding(.horizontal)

                // Cost per kWh comparison
                if let woodKWh = woodPricePerKWh {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Energy Cost Comparison")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                        ComparisonRow(label: "Your wood", price: woodKWh, currency: currency, isLowest: woodKWh < gasPricePerKWh)
                        ComparisonRow(label: "Natural gas", price: gasPricePerKWh, currency: currency, isLowest: gasPricePerKWh < woodKWh)
                        ComparisonRow(label: "Electricity", price: electricityPricePerKWh, currency: currency, isLowest: false)
                    }
                    .padding()
                    .background(.secondarySystemBackground, in: RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal)
                }

                // Delivery list
                if deliveries.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "shippingbox")
                            .font(.largeTitle)
                            .foregroundColor(.secondary)
                        Text("No deliveries logged yet")
                            .foregroundColor(.secondary)
                        Button("Log a Delivery") { showAddDelivery = true }
                            .buttonStyle(.borderedProminent)
                    }
                    .padding(.top, 20)
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Deliveries")
                            .font(.headline)
                            .padding(.horizontal)
                        ForEach(deliveries) { delivery in
                            DeliveryRowView(delivery: delivery, currency: currency)
                                .padding(.horizontal)
                        }
                    }
                }
            }
            .padding(.vertical)
        }
    }
}

struct CostCard: View {
    let label: String
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.caption).foregroundColor(.secondary)
            Text(value).font(.title3).fontWeight(.semibold)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.secondarySystemBackground, in: RoundedRectangle(cornerRadius: 14))
    }
}

struct ComparisonRow: View {
    let label: String
    let price: Double
    let currency: String
    let isLowest: Bool
    var body: some View {
        HStack {
            if isLowest { Image(systemName: "checkmark.circle.fill").foregroundColor(.green) }
            Text(label).foregroundColor(isLowest ? .primary : .secondary)
            Spacer()
            Text("\(currency) \(price.formatted(.number.precision(.fractionLength(3...3))))/kWh")
                .fontWeight(isLowest ? .semibold : .regular)
        }
    }
}

struct DeliveryRowView: View {
    let delivery: Delivery
    let currency: String
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    if delivery.certifiedSustainable {
                        Image(systemName: "leaf.fill").foregroundColor(.green).font(.caption)
                    }
                    Text("\(delivery.logCount) logs")
                        .fontWeight(.semibold)
                    if let woodType = delivery.woodType {
                        Text("· \(woodType.icon) \(woodType.name)")
                            .foregroundColor(.secondary)
                    }
                }
                Text(delivery.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption).foregroundColor(.secondary)
                if let supplier = delivery.supplier, !supplier.isEmpty {
                    Text(supplier).font(.caption).foregroundColor(.secondary)
                }
            }
            Spacer()
            VStack(alignment: .trailing) {
                Text("\(currency) \(delivery.priceTotal.formatted(.number.precision(.fractionLength(0...2))))")
                    .fontWeight(.semibold)
                Text("\(currency) \(delivery.costPerLog.formatted(.number.precision(.fractionLength(2...2))))/log")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .padding(12)
        .background(.secondarySystemBackground, in: RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Add Delivery Sheet

struct AddDeliveryView: View {
    let pile: WoodPile
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var woodTypes: [WoodType]
    @AppStorage("currency") private var currency: String = "EUR"

    @State private var date: Date = .now
    @State private var logCount: Int = 100
    @State private var priceTotal: Double = 0
    @State private var selectedWoodType: WoodType?
    @State private var supplier: String = ""
    @State private var certifiedSustainable = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Delivery Details") {
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    Stepper("Logs: \(logCount)", value: $logCount, in: 1...10000, step: 10)
                    HStack {
                        Text("Total Price (\(currency))")
                        Spacer()
                        TextField("0.00", value: $priceTotal, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                }
                Section("Wood Type") {
                    Picker("Type", selection: $selectedWoodType) {
                        Text("None").tag(Optional<WoodType>.none)
                        ForEach(woodTypes) { wt in
                            Text("\(wt.icon) \(wt.name)").tag(Optional(wt))
                        }
                    }
                }
                Section("Supplier") {
                    TextField("Supplier name (optional)", text: $supplier)
                    Toggle("Certified Sustainable", isOn: $certifiedSustainable)
                }
            }
            .navigationTitle("Log Delivery")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(priceTotal <= 0)
                }
            }
        }
    }

    private func save() {
        let delivery = Delivery(
            date: date,
            logCount: logCount,
            priceTotal: priceTotal,
            currency: currency,
            woodType: selectedWoodType,
            supplier: supplier.isEmpty ? nil : supplier,
            certifiedSustainable: certifiedSustainable,
            pile: pile
        )
        context.insert(delivery)
        pile.deliveries.append(delivery)
        dismiss()
    }
}
