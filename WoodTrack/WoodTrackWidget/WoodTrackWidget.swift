import WidgetKit
import SwiftUI

// MARK: - AppGroup data layer (mirrored from main app)

private let appGroupID = "group.com.woodtrack.app"
private let widgetDataKey = "widgetData"

private struct WidgetData: Codable {
    var pileName: String
    var logCount: Int
    var daysRemaining: Int?
    var updatedAt: Date
}

private func loadWidgetData() -> WidgetData? {
    guard let defaults = UserDefaults(suiteName: appGroupID),
          let data = defaults.data(forKey: widgetDataKey) else { return nil }
    return try? JSONDecoder().decode(WidgetData.self, from: data)
}

// MARK: - Timeline entry

struct WoodTrackEntry: TimelineEntry {
    let date: Date
    let pileName: String
    let logCount: Int
    let daysRemaining: Int?
}

// MARK: - Provider

struct WoodTrackProvider: TimelineProvider {
    func placeholder(in context: Context) -> WoodTrackEntry {
        WoodTrackEntry(date: .now, pileName: "My Woodpile", logCount: 142, daysRemaining: 18)
    }

    func getSnapshot(in context: Context, completion: @escaping (WoodTrackEntry) -> Void) {
        completion(entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WoodTrackEntry>) -> Void) {
        let current = entry()
        // Refresh at the start of the next day
        let tomorrow = Calendar.current.startOfDay(for: Date().addingTimeInterval(86_400))
        completion(Timeline(entries: [current], policy: .after(tomorrow)))
    }

    private func entry() -> WoodTrackEntry {
        let data = loadWidgetData()
        return WoodTrackEntry(
            date: .now,
            pileName: data?.pileName ?? "Woodpile",
            logCount: data?.logCount ?? 0,
            daysRemaining: data?.daysRemaining
        )
    }
}

// MARK: - Widget views

struct WoodTrackWidgetEntryView: View {
    var entry: WoodTrackEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        switch family {
        case .systemSmall:
            SmallWidgetView(entry: entry)
        case .accessoryRectangular:
            LockScreenWidgetView(entry: entry)
        default:
            SmallWidgetView(entry: entry)
        }
    }
}

// MARK: - Small home screen widget

struct SmallWidgetView: View {
    let entry: WoodTrackEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(entry.pileName)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Spacer(minLength: 0)

            // Depleting log stack illustration
            LogStackView(count: entry.logCount)
                .frame(height: 32)

            Text("\(entry.logCount)")
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .minimumScaleFactor(0.6)
                .lineLimit(1)

            Text("logs")
                .font(.caption2)
                .foregroundStyle(.secondary)

            Spacer(minLength: 0)

            if let days = entry.daysRemaining {
                Text("~\(days)d left")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(days < 14 ? Color.orange : Color.secondary)
            } else {
                Text("No burn data")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

// MARK: - Lock screen widget (.accessoryRectangular)

struct LockScreenWidgetView: View {
    let entry: WoodTrackEntry

    var body: some View {
        let daysText = entry.daysRemaining.map { "~\($0) days left" } ?? "Take a snapshot"
        Text("🪵 \(entry.logCount) logs · \(daysText)")
            .font(.caption)
            .minimumScaleFactor(0.7)
            .widgetAccentable()
            .containerBackground(.fill.tertiary, for: .widget)
    }
}

// MARK: - Log stack illustration

struct LogStackView: View {
    let count: Int

    private var fillLevel: Double {
        // Clamp to 0–1: 0 = empty, 300+ = full
        min(1.0, Double(count) / 300.0)
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                // Background (empty)
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color(.systemGray5))
                    .frame(width: geo.size.width, height: geo.size.height)

                // Fill (logs remaining)
                RoundedRectangle(cornerRadius: 3)
                    .fill(
                        LinearGradient(
                            colors: [.orange.opacity(0.8), .brown],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: geo.size.width, height: geo.size.height * fillLevel)

                // Log lines overlay
                VStack(spacing: geo.size.height / 5) {
                    ForEach(0..<4, id: \.self) { _ in
                        Capsule()
                            .fill(Color.white.opacity(0.25))
                            .frame(height: 1.5)
                    }
                }
                .frame(width: geo.size.width - 4, height: geo.size.height - 4)
            }
        }
    }
}

// MARK: - Widget configuration

struct WoodTrackWidget: Widget {
    let kind: String = "WoodTrackWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: WoodTrackProvider()) { entry in
            WoodTrackWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("WoodTrack")
        .description("Your woodpile at a glance.")
        .supportedFamilies([.systemSmall, .accessoryRectangular])
    }
}

// MARK: - Previews

#Preview("Small", as: .systemSmall) {
    WoodTrackWidget()
} timeline: {
    WoodTrackEntry(date: .now, pileName: "Garden shed", logCount: 147, daysRemaining: 24)
    WoodTrackEntry(date: .now, pileName: "Garden shed", logCount: 12, daysRemaining: 2)
}

#Preview("Lock screen", as: .accessoryRectangular) {
    WoodTrackWidget()
} timeline: {
    WoodTrackEntry(date: .now, pileName: "Garden shed", logCount: 147, daysRemaining: 24)
}
