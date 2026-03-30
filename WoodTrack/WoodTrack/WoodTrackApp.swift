import SwiftUI
import SwiftData

@main
struct WoodTrackApp: App {
    @StateObject private var store = StoreKitManager()

    let container: ModelContainer = {
        let schema = Schema([
            WoodPile.self,
            Snapshot.self,
            Delivery.self,
            WoodType.self,
        ])
        let config = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .automatic
        )
        do {
            return try ModelContainer(for: schema, configurations: config)
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
        }
        .modelContainer(container)
    }
}

// Handles onboarding gate + seeds default WoodTypes on first launch
struct RootView: View {
    @Environment(\.modelContext) private var context
    @Query private var woodTypes: [WoodType]
    @AppStorage("onboardingComplete") private var onboardingComplete = false
    @AppStorage("defaultPileCreated") private var defaultPileCreated = false

    var body: some View {
        Group {
            if onboardingComplete {
                ContentView()
            } else {
                OnboardingView(onComplete: {
                    onboardingComplete = true
                })
            }
        }
        .onAppear {
            seedDefaultDataIfNeeded()
        }
    }

    private func seedDefaultDataIfNeeded() {
        if woodTypes.isEmpty {
            for woodType in WoodType.defaults {
                context.insert(woodType)
            }
        }
        if !defaultPileCreated {
            let pile = WoodPile(name: "My Woodpile")
            context.insert(pile)
            defaultPileCreated = true
        }
    }
}
