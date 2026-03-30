import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: StoreKitManager
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView()
                .tabItem {
                    Label("Dashboard", systemImage: "house.fill")
                }
                .tag(0)

            HistoryView()
                .tabItem {
                    Label("History", systemImage: "clock.fill")
                }
                .tag(1)

            Group {
                if store.isPro {
                    CostsView()
                } else {
                    LockedTabView(feature: "Cost Tracking") {
                        store.showPaywall = true
                    }
                }
            }
            .tabItem {
                Label("Costs", systemImage: "eurosign.circle.fill")
            }
            .tag(2)

            Group {
                if store.isPro {
                    InsightsView()
                } else {
                    LockedTabView(feature: "Stats & Insights") {
                        store.showPaywall = true
                    }
                }
            }
            .tabItem {
                Label("Insights", systemImage: "chart.bar.fill")
            }
            .tag(3)

            SettingsView()
                .tabItem {
                    Label("Settings", systemImage: "gearshape.fill")
                }
                .tag(4)
        }
        .sheet(isPresented: $store.showPaywall) {
            PaywallView()
        }
    }
}

struct LockedTabView: View {
    let feature: String
    let onUnlock: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "lock.fill")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            Text(feature)
                .font(.title2)
                .fontWeight(.semibold)
            Text("Unlock with WoodTrack Pro")
                .foregroundColor(.secondary)
            Button("Get Pro", action: onUnlock)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
