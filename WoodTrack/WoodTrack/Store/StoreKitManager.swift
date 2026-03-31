import StoreKit
import SwiftUI

@MainActor
class StoreKitManager: ObservableObject {
    @Published var isPro: Bool = false
    @Published var products: [Product] = []
    @Published var purchaseInProgress: Bool = false
    @Published var showPaywall: Bool = false
    @Published var errorMessage: String?

    let proProductID = "com.woodtrack.app.pro"

    private var transactionListenerTask: Task<Void, Never>?

    init() {
        transactionListenerTask = Task { await listenForTransactions() }
        Task { await checkCurrentEntitlements() }
        Task { await loadProducts() }
    }

    deinit {
        transactionListenerTask?.cancel()
    }

    // MARK: - Products

    func loadProducts() async {
        do {
            products = try await Product.products(for: [proProductID])
        } catch {
            errorMessage = "Could not load products: \(error.localizedDescription)"
        }
    }

    var proProduct: Product? {
        products.first(where: { $0.id == proProductID })
    }

    // MARK: - Purchase

    func purchase() async {
        guard let product = proProduct else {
            errorMessage = "Product not available"
            return
        }
        purchaseInProgress = true
        defer { purchaseInProgress = false }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await transaction.finish()
                isPro = true
                showPaywall = false
            case .userCancelled:
                break
            case .pending:
                errorMessage = "Purchase is pending approval"
            @unknown default:
                break
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Restore

    func restorePurchases() async {
        do {
            try await AppStore.sync()
            await checkCurrentEntitlements()
        } catch {
            errorMessage = "Restore failed: \(error.localizedDescription)"
        }
    }

    // MARK: - Entitlements check

    func checkCurrentEntitlements() async {
        var hasPro = false
        for await result in Transaction.currentEntitlements {
            do {
                let transaction = try checkVerified(result)
                if transaction.productID == proProductID,
                   transaction.revocationDate == nil {
                    hasPro = true
                }
            } catch {
                // Unverified transaction — ignore
            }
        }
        isPro = hasPro
    }

    // MARK: - Transaction listener (runs for app lifetime)

    private func listenForTransactions() async {
        for await result in Transaction.updates {
            do {
                let transaction = try checkVerified(result)
                if transaction.productID == proProductID {
                    if transaction.revocationDate != nil {
                        // Purchase was refunded
                        isPro = false
                    } else {
                        isPro = true
                    }
                    await transaction.finish()
                }
            } catch {
                // Unverified — skip
            }
        }
    }

    // MARK: - Verification helper

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified(_, let error):
            throw error
        case .verified(let value):
            return value
        }
    }
}
