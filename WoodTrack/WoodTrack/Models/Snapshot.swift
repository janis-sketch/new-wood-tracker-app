import Foundation
import SwiftData

@Model
final class Snapshot {
    var id: UUID
    var takenAt: Date
    var photoPath: String
    var logCount: Int
    var confidence: String
    var aiNotes: String?
    var manuallyAdjusted: Bool
    var weatherTemp: Double?
    var pile: WoodPile?

    init(
        id: UUID = UUID(),
        takenAt: Date = .now,
        photoPath: String,
        logCount: Int,
        confidence: String = "high",
        aiNotes: String? = nil,
        manuallyAdjusted: Bool = false,
        weatherTemp: Double? = nil,
        pile: WoodPile? = nil
    ) {
        self.id = id
        self.takenAt = takenAt
        self.photoPath = photoPath
        self.logCount = logCount
        self.confidence = confidence
        self.aiNotes = aiNotes
        self.manuallyAdjusted = manuallyAdjusted
        self.weatherTemp = weatherTemp
        self.pile = pile
    }

    var confidenceColor: String {
        switch confidence {
        case "high": return "green"
        case "medium": return "yellow"
        default: return "red"
        }
    }

    var photoURL: URL? {
        URL(fileURLWithPath: photoPath)
    }
}
