import SwiftUI
import SwiftData

// Centralised AppStorage keys to avoid string typos
enum SettingsKey {
    static let coldSnapThreshold = "coldSnapThreshold"
    static let lowStockThreshold = "lowStockThreshold"
    static let heatingSeasonStartMonth = "heatingSeasonStartMonth"
    static let heatingSeasonEndMonth = "heatingSeasonEndMonth"
    static let householdSize = "householdSize"
    static let currency = "currency"
    static let useMetric = "useMetric"
    static let gasPricePerKWh = "gasPricePerKWh"
    static let electricityPricePerKWh = "electricityPricePerKWh"
    static let defaultPileCreated = "defaultPileCreated"
    static let onboardingComplete = "onboardingComplete"
}

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \WoodPile.createdAt) private var piles: [WoodPile]
    @Query(sort: \WoodType.name) private var woodTypes: [WoodType]
    @EnvironmentObject var store: StoreKitManager

    // Heating season
    @AppStorage(SettingsKey.heatingSeasonStartMonth) private var seasonStartMonth: Int = 10
    @AppStorage(SettingsKey.heatingSeasonEndMonth) private var seasonEndMonth: Int = 4

    // Household
    @AppStorage(SettingsKey.householdSize) private var householdSize: Int = 2

    // Currency & units
    @AppStorage(SettingsKey.currency) private var currency: String = "EUR"
    @AppStorage(SettingsKey.useMetric) private var useMetric: Bool = true

    // Energy reference prices
    @AppStorage(SettingsKey.gasPricePerKWh) private var gasPricePerKWh: Double = 0.11
    @AppStorage(SettingsKey.electricityPricePerKWh) private var electricityPricePerKWh: Double = 0.25

    // Alerts
    @AppStorage(SettingsKey.coldSnapThreshold) private var coldSnapThreshold: Double = 2.0
    @AppStorage(SettingsKey.lowStockThreshold) private var lowStockThreshold: Int = 14

    @State private var showAddPile = false
    @State private var showAddWoodType = false
    @State private var editingPile: WoodPile?
    @State private var pileName: String = ""

    var body: some View {
        NavigationStack {
            Form {
                pilesSection
                woodTypesSection
                heatingSeasonSection
                householdSection
                currencySection
                energyPricesSection
                alertsSection
                aboutSection
            }
            .navigationTitle("Settings")
            .sheet(isPresented: $showAddPile) {
                AddPileView()
            }
            .sheet(isPresented: $showAddWoodType) {
                AddWoodTypeView()
            }
            .alert("Rename Pile", isPresented: .init(
                get: { editingPile != nil },
                set: { if !$0 { editingPile = nil } }
            )) {
                TextField("Pile name", text: $pileName)
                Button("Save") {
                    editingPile?.name = pileName
                    editingPile = nil
                }
                Button("Cancel", role: .cancel) { editingPile = nil }
            }
        }
    }

    // MARK: - Sections

    private var pilesSection: some View {
        Section {
            ForEach(piles) { pile in
                HStack {
                    Image(systemName: "archivebox.fill")
                        .foregroundColor(.accentColor)
                    VStack(alignment: .leading) {
                        Text(pile.name)
                        if let loc = pile.location, !loc.isEmpty {
                            Text(loc).font(.caption).foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                    Button("Rename") {
                        pileName = pile.name
                        editingPile = pile
                    }
                    .font(.caption)
                    .buttonStyle(.borderless)
                }
            }
            .onDelete(perform: deletePiles)

            Button(action: {
                if piles.count >= 1 && !store.isPro {
                    store.showPaywall = true
                } else {
                    showAddPile = true
                }
            }) {
                Label("Add Pile", systemImage: "plus")
            }
            .foregroundColor(piles.count >= 1 && !store.isPro ? .secondary : .accentColor)
        } header: {
            HStack {
                Text("Piles")
                if piles.count >= 1 && !store.isPro {
                    Spacer()
                    ProBadge()
                }
            }
        }
    }

    private var woodTypesSection: some View {
        Section {
            ForEach(woodTypes) { wt in
                HStack {
                    Text(wt.icon)
                    Text(wt.name)
                    Spacer()
                    Text("\(wt.heatValueKWhPerKg, format: .number.precision(.fractionLength(1))) kWh/kg")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .onDelete { offsets in
                offsets.map { woodTypes[$0] }.filter { $0.isCustom }.forEach { context.delete($0) }
            }

            Button(action: { showAddWoodType = true }) {
                Label("Add Custom Wood Type", systemImage: "plus")
            }
        } header: {
            Text("Wood Type Library")
        } footer: {
            Text("Pre-seeded types cannot be deleted.")
                .font(.caption)
        }
    }

    private var heatingSeasonSection: some View {
        Section("Heating Season") {
            Picker("Start Month", selection: $seasonStartMonth) {
                ForEach(1...12, id: \.self) { m in
                    Text(monthName(m)).tag(m)
                }
            }
            Picker("End Month", selection: $seasonEndMonth) {
                ForEach(1...12, id: \.self) { m in
                    Text(monthName(m)).tag(m)
                }
            }
        }
    }

    private var householdSection: some View {
        Section("Household") {
            Stepper("Household size: \(householdSize) person\(householdSize == 1 ? "" : "s")",
                    value: $householdSize, in: 1...10)
        }
    }

    private var currencySection: some View {
        Section("Currency & Units") {
            Picker("Currency", selection: $currency) {
                ForEach(["EUR", "GBP", "USD", "CAD", "CHF", "SEK", "NOK", "DKK"], id: \.self) {
                    Text($0).tag($0)
                }
            }
            Toggle("Use Metric (kg / °C)", isOn: $useMetric)
        }
    }

    private var energyPricesSection: some View {
        Section {
            HStack {
                Text("Gas price (\(currency)/kWh)")
                Spacer()
                TextField("0.11", value: $gasPricePerKWh, format: .number.precision(.fractionLength(3...3)))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 80)
            }
            HStack {
                Text("Electricity (\(currency)/kWh)")
                Spacer()
                TextField("0.25", value: $electricityPricePerKWh, format: .number.precision(.fractionLength(3...3)))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 80)
            }
        } header: {
            Text("Reference Energy Prices")
        } footer: {
            Text("Used for cost-per-kWh comparisons in the Costs tab.")
                .font(.caption)
        }
    }

    private var alertsSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                Text("Cold snap warning below \(Int(coldSnapThreshold))°\(useMetric ? "C" : "F")")
                Slider(value: $coldSnapThreshold, in: -10...10, step: 1)
                    .tint(.cyan)
            }
            Stepper("Low stock warning: \(lowStockThreshold) days",
                    value: $lowStockThreshold, in: 3...60)
        } header: {
            Text("Alerts")
        } footer: {
            Text("Alerts shown when forecast drops below threshold and remaining days < 21.")
        }
    }

    private var aboutSection: some View {
        Section("About") {
            HStack {
                Text("Version")
                Spacer()
                Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                    .foregroundColor(.secondary)
            }
            Button("Restore Purchases") {
                Task { await store.restorePurchases() }
            }
            Link("Privacy Policy", destination: URL(string: "https://woodtrack.app/privacy")!)
        }
    }

    // MARK: - Helpers

    private func deletePiles(_ offsets: IndexSet) {
        offsets.map { piles[$0] }.forEach { context.delete($0) }
    }

    private func monthName(_ m: Int) -> String {
        DateFormatter().monthSymbols[m - 1]
    }
}

// MARK: - Add Pile Sheet

struct AddPileView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var name = ""
    @State private var location = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Pile Details") {
                    TextField("Name (e.g. Garden shed)", text: $name)
                    TextField("Location (optional)", text: $location)
                }
            }
            .navigationTitle("Add Pile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        let pile = WoodPile(name: name, location: location.isEmpty ? nil : location)
                        context.insert(pile)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

// MARK: - Add Wood Type Sheet

struct AddWoodTypeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var name = ""
    @State private var heatValue: Double = 4.0
    @State private var avgWeight: Double = 2.5
    @State private var icon = "🪵"

    var body: some View {
        NavigationStack {
            Form {
                Section("Wood Type") {
                    TextField("Name", text: $name)
                    TextField("Icon (emoji)", text: $icon)
                }
                Section("Heat Properties") {
                    HStack {
                        Text("Heat value (kWh/kg)")
                        Spacer()
                        TextField("4.0", value: $heatValue, format: .number.precision(.fractionLength(1...1)))
                            .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 60)
                    }
                    HStack {
                        Text("Avg log weight (kg)")
                        Spacer()
                        TextField("2.5", value: $avgWeight, format: .number.precision(.fractionLength(1...1)))
                            .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 60)
                    }
                }
            }
            .navigationTitle("Add Wood Type")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        let wt = WoodType(name: name, heatValueKWhPerKg: heatValue, avgKgPerLog: avgWeight, icon: icon, isCustom: true)
                        context.insert(wt)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

// MARK: - Shared UI component

struct ProBadge: View {
    var body: some View {
        Text("PRO")
            .font(.caption2)
            .fontWeight(.bold)
            .foregroundColor(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.orange, in: Capsule())
    }
}
