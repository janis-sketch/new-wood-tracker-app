import SwiftUI
import SwiftData

struct HistoryView: View {
    @Query(sort: \WoodPile.createdAt) private var piles: [WoodPile]
    @AppStorage("selectedPileID") private var selectedPileIDString: String = ""
    @State private var selectedSnapshot: Snapshot?

    private var selectedPile: WoodPile? {
        if let id = UUID(uuidString: selectedPileIDString),
           let pile = piles.first(where: { $0.id == id }) {
            return pile
        }
        return piles.first
    }

    var body: some View {
        NavigationStack {
            Group {
                if let pile = selectedPile, !pile.snapshots.isEmpty {
                    content(pile: pile)
                } else {
                    emptyState
                }
            }
            .navigationTitle("History")
            .sheet(item: $selectedSnapshot) { snap in
                SnapshotDetailView(snapshot: snap)
            }
        }
    }

    private func content(pile: WoodPile) -> some View {
        let sorted = pile.sortedSnapshots
        return ScrollView {
            VStack(spacing: 16) {
                HeatmapCalendarView(snapshots: sorted)
                    .padding(.horizontal)

                LazyVStack(spacing: 12) {
                    ForEach(Array(sorted.enumerated()), id: \.element.id) { idx, snap in
                        let prevSnap = idx + 1 < sorted.count ? sorted[idx + 1] : nil
                        SnapshotRowView(snapshot: snap, previousSnapshot: prevSnap)
                            .onTapGesture { selectedSnapshot = snap }
                    }
                }
                .padding(.horizontal)
            }
            .padding(.vertical)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 56))
                .foregroundColor(.secondary)
            Text("No snapshot history yet")
                .font(.title3)
                .fontWeight(.medium)
            Text("Take your first snapshot from the Dashboard")
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }
}

// MARK: - Heatmap Calendar

struct HeatmapCalendarView: View {
    let snapshots: [Snapshot]

    private var dailyBurn: [Date: Int] {
        var result: [Date: Int] = [:]
        let cal = Calendar.current
        let sorted = snapshots.sorted { $0.takenAt < $1.takenAt }
        for i in 1..<sorted.count {
            let burned = max(0, sorted[i - 1].logCount - sorted[i].logCount)
            let key = cal.startOfDay(for: sorted[i].takenAt)
            result[key, default: 0] += burned
        }
        return result
    }

    private var maxBurn: Int {
        dailyBurn.values.max() ?? 1
    }

    // Last 10 weeks
    private var weeks: [[Date?]] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        let numDays = 70
        let dates: [Date] = (0..<numDays).compactMap {
            cal.date(byAdding: .day, value: -(numDays - 1 - $0), to: today)
        }
        return stride(from: 0, to: dates.count, by: 7).map {
            Array(dates[$0..<min($0 + 7, dates.count)])
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Burn Intensity")
                .font(.caption)
                .foregroundColor(.secondary)

            HStack(alignment: .top, spacing: 3) {
                ForEach(Array(weeks.enumerated()), id: \.offset) { _, week in
                    VStack(spacing: 3) {
                        ForEach(week, id: \.self) { date in
                            if let date {
                                let burn = dailyBurn[date] ?? 0
                                let intensity = maxBurn > 0 ? Double(burn) / Double(maxBurn) : 0
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(heatColor(intensity: intensity))
                                    .frame(width: 12, height: 12)
                            } else {
                                Color.clear.frame(width: 12, height: 12)
                            }
                        }
                    }
                }
            }

            // Legend
            HStack(spacing: 4) {
                Text("Less")
                    .font(.caption2)
                    .foregroundColor(.secondary)
                ForEach([0.0, 0.25, 0.5, 0.75, 1.0], id: \.self) { val in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(heatColor(intensity: val))
                        .frame(width: 10, height: 10)
                }
                Text("More")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .padding(12)
        .background(.secondarySystemBackground, in: RoundedRectangle(cornerRadius: 12))
    }

    private func heatColor(intensity: Double) -> Color {
        if intensity == 0 { return Color(.systemGray5) }
        return Color.orange.opacity(0.2 + intensity * 0.8)
    }
}

// MARK: - Snapshot Row

struct SnapshotRowView: View {
    let snapshot: Snapshot
    let previousSnapshot: Snapshot?

    private var delta: Int? {
        guard let prev = previousSnapshot else { return nil }
        return prev.logCount - snapshot.logCount
    }

    var body: some View {
        HStack(spacing: 12) {
            // Thumbnail
            Group {
                if let url = snapshot.photoURL,
                   let data = try? Data(contentsOf: url),
                   let uiImage = UIImage(data: data) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                } else {
                    Color(.systemGray5)
                        .overlay {
                            Image(systemName: "photo")
                                .foregroundColor(.secondary)
                        }
                }
            }
            .frame(width: 60, height: 60)
            .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("\(snapshot.logCount) logs")
                        .font(.headline)
                    if snapshot.manuallyAdjusted {
                        Image(systemName: "pencil.circle.fill")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    if let temp = snapshot.weatherTemp {
                        HStack(spacing: 2) {
                            Image(systemName: "thermometer")
                                .font(.caption)
                            Text("\(Int(temp))°C")
                                .font(.caption)
                        }
                        .foregroundColor(.secondary)
                    }
                }
                Text(snapshot.takenAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundColor(.secondary)
                if let d = delta {
                    HStack(spacing: 4) {
                        Image(systemName: d > 0 ? "flame.fill" : d < 0 ? "plus" : "minus")
                            .font(.caption)
                            .foregroundColor(d > 0 ? .orange : .green)
                        Text(d > 0 ? "\(d) burned" : d < 0 ? "\(abs(d)) added" : "No change")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(.tertiaryLabel)
        }
        .padding(12)
        .background(.secondarySystemBackground, in: RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Snapshot Detail Sheet

struct SnapshotDetailView: View {
    let snapshot: Snapshot
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if let url = snapshot.photoURL,
                       let data = try? Data(contentsOf: url),
                       let uiImage = UIImage(data: data) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    VStack(spacing: 12) {
                        infoRow("Log Count", value: "\(snapshot.logCount)")
                        infoRow("Taken", value: snapshot.takenAt.formatted(date: .long, time: .shortened))
                        infoRow("AI Confidence", value: snapshot.confidence.capitalized)
                        if let temp = snapshot.weatherTemp {
                            infoRow("Temperature", value: "\(Int(temp))°C")
                        }
                        if snapshot.manuallyAdjusted {
                            infoRow("Entry", value: "Manually adjusted")
                        }
                        if let notes = snapshot.aiNotes, !notes.isEmpty {
                            infoRow("AI Notes", value: notes)
                        }
                    }
                    .padding()
                    .background(.secondarySystemBackground, in: RoundedRectangle(cornerRadius: 16))
                    .padding(.horizontal)
                }
                .padding()
            }
            .navigationTitle("Snapshot")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func infoRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.medium)
                .multilineTextAlignment(.trailing)
        }
    }
}
