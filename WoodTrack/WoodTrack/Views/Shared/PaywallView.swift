import SwiftUI
import StoreKit

struct PaywallView: View {
    @EnvironmentObject var store: StoreKitManager
    @Environment(\.dismiss) private var dismiss

    private let proFeatures: [(icon: String, color: Color, title: String, detail: String)] = [
        ("archivebox.fill",       .orange, "Multiple Piles",       "Track as many woodpiles as you need"),
        ("chart.bar.fill",        .blue,   "Stats & Insights",     "CO₂, kWh, burn trends, year-over-year"),
        ("eurosign.circle.fill",  .green,  "Cost Tracking",        "Log deliveries, compare vs. gas/electricity"),
        ("square.grid.2x2.fill",  .purple, "Home & Lock Widgets",  "Live log count on your home screen"),
        ("cloud.sun.fill",        .cyan,   "Weather Integration",  "Forecast strip + cold snap warnings"),
        ("bell.badge.fill",       .red,    "Smart Alerts",         "Low stock & cold snap push notifications"),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    VStack(spacing: 8) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 56))
                            .foregroundStyle(
                                LinearGradient(colors: [.orange, .red], startPoint: .top, endPoint: .bottom)
                            )
                        Text("WoodTrack Pro")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                        Text("Everything you need to manage your heating season")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                    .padding(.top, 20)

                    // Feature list
                    VStack(spacing: 12) {
                        ForEach(proFeatures, id: \.title) { feature in
                            FeatureRow(
                                icon: feature.icon,
                                color: feature.color,
                                title: feature.title,
                                detail: feature.detail
                            )
                        }
                    }
                    .padding(.horizontal)

                    // Price + purchase button
                    VStack(spacing: 12) {
                        if let product = store.proProduct {
                            Text(product.displayPrice)
                                .font(.title2)
                                .fontWeight(.bold)
                            Text("One-time purchase · No subscription")
                                .font(.caption)
                                .foregroundColor(.secondary)

                            Button(action: {
                                Task { await store.purchase() }
                            }) {
                                Group {
                                    if store.purchaseInProgress {
                                        ProgressView()
                                            .tint(.white)
                                            .frame(maxWidth: .infinity)
                                    } else {
                                        Text("Get WoodTrack Pro")
                                            .font(.headline)
                                            .frame(maxWidth: .infinity)
                                    }
                                }
                                .padding()
                                .background(
                                    LinearGradient(colors: [.orange, .red], startPoint: .leading, endPoint: .trailing),
                                    in: RoundedRectangle(cornerRadius: 14)
                                )
                                .foregroundColor(.white)
                            }
                            .disabled(store.purchaseInProgress)
                        } else {
                            // Products still loading
                            ProgressView("Loading…")
                                .padding()
                        }

                        Button("Restore Purchases") {
                            Task { await store.restorePurchases() }
                        }
                        .foregroundColor(.secondary)

                        if let error = store.errorMessage {
                            Text(error)
                                .font(.caption)
                                .foregroundColor(.red)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal)
                        }
                    }
                    .padding(.horizontal)

                    // Legal footer
                    Text("Payment charged at confirmation. No subscription — permanent unlock.")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                        .padding(.bottom, 20)
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Not Now") { dismiss() }
                        .foregroundColor(.secondary)
                }
            }
        }
        .task {
            if store.products.isEmpty {
                await store.loadProducts()
            }
        }
    }
}

struct FeatureRow: View {
    let icon: String
    let color: Color
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(color.opacity(0.15))
                    .frame(width: 40, height: 40)
                Image(systemName: icon)
                    .foregroundColor(color)
                    .font(.system(size: 18))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .fontWeight(.semibold)
                Text(detail)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
        }
        .padding(12)
        .background(.secondarySystemBackground, in: RoundedRectangle(cornerRadius: 12))
    }
}
