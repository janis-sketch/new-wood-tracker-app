import Foundation
import SwiftData

@Model
final class WoodType {
    var id: UUID
    var name: String
    var heatValueKWhPerKg: Double
    var avgKgPerLog: Double
    var icon: String
    var isCustom: Bool

    init(
        id: UUID = UUID(),
        name: String,
        heatValueKWhPerKg: Double,
        avgKgPerLog: Double,
        icon: String,
        isCustom: Bool = false
    ) {
        self.id = id
        self.name = name
        self.heatValueKWhPerKg = heatValueKWhPerKg
        self.avgKgPerLog = avgKgPerLog
        self.icon = icon
        self.isCustom = isCustom
    }
}

// Pre-seeded wood types with real heat values (kWh/kg) and avg log weight (kg)
extension WoodType {
    static var defaults: [WoodType] {
        [
            WoodType(name: "Oak",    heatValueKWhPerKg: 4.2, avgKgPerLog: 3.5, icon: "🌳"),
            WoodType(name: "Beech",  heatValueKWhPerKg: 4.2, avgKgPerLog: 3.2, icon: "🌿"),
            WoodType(name: "Ash",    heatValueKWhPerKg: 4.1, avgKgPerLog: 3.0, icon: "🌲"),
            WoodType(name: "Birch",  heatValueKWhPerKg: 3.9, avgKgPerLog: 2.5, icon: "🍂"),
            WoodType(name: "Pine",   heatValueKWhPerKg: 3.7, avgKgPerLog: 2.2, icon: "🌲"),
            WoodType(name: "Spruce", heatValueKWhPerKg: 3.6, avgKgPerLog: 2.0, icon: "🌲"),
            WoodType(name: "Cherry", heatValueKWhPerKg: 4.0, avgKgPerLog: 2.8, icon: "🌸"),
            WoodType(name: "Walnut", heatValueKWhPerKg: 4.1, avgKgPerLog: 3.0, icon: "🌰"),
        ]
    }
}
