import Foundation
import SwiftData

@Model
final class WoodPile {
    var id: UUID
    var name: String
    var location: String?
    var createdAt: Date
    var woodType: WoodType?

    @Relationship(deleteRule: .cascade, inverse: \Snapshot.pile)
    var snapshots: [Snapshot] = []

    @Relationship(deleteRule: .cascade, inverse: \Delivery.pile)
    var deliveries: [Delivery] = []

    init(
        id: UUID = UUID(),
        name: String,
        location: String? = nil,
        createdAt: Date = .now,
        woodType: WoodType? = nil
    ) {
        self.id = id
        self.name = name
        self.location = location
        self.createdAt = createdAt
        self.woodType = woodType
    }

    var sortedSnapshots: [Snapshot] {
        snapshots.sorted { $0.takenAt > $1.takenAt }
    }

    var latestSnapshot: Snapshot? {
        sortedSnapshots.first
    }

    var currentLogCount: Int {
        latestSnapshot?.logCount ?? 0
    }
}
