import Foundation
import SwiftData

@Model
final class Delivery {
    var id: UUID
    var date: Date
    var logCount: Int
    var priceTotal: Double
    var currency: String
    var woodType: WoodType?
    var supplier: String?
    var certifiedSustainable: Bool
    var pile: WoodPile?

    init(
        id: UUID = UUID(),
        date: Date = .now,
        logCount: Int,
        priceTotal: Double,
        currency: String = "EUR",
        woodType: WoodType? = nil,
        supplier: String? = nil,
        certifiedSustainable: Bool = false,
        pile: WoodPile? = nil
    ) {
        self.id = id
        self.date = date
        self.logCount = logCount
        self.priceTotal = priceTotal
        self.currency = currency
        self.woodType = woodType
        self.supplier = supplier
        self.certifiedSustainable = certifiedSustainable
        self.pile = pile
    }

    var costPerLog: Double {
        guard logCount > 0 else { return 0 }
        return priceTotal / Double(logCount)
    }
}
