import SwiftUI
import SwiftData

struct SnapshotReviewView: View {
    let result: VisionResult?  // nil = offline / manual entry
    let image: UIImage
    let pile: WoodPile
    let onSave: (Snapshot) -> Void
    let onRetake: () -> Void

    @Environment(\.modelContext) private var context
    @State private var adjustedCount: Int = 0
    @State private var isSaving = false

    private var isOffline: Bool { result == nil }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Photo
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 340)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .overlay(alignment: .topTrailing) {
                        if !isOffline {
                            confidenceBadge
                                .padding(10)
                        }
                    }

                // Offline banner
                if isOffline {
                    HStack {
                        Image(systemName: "wifi.slash")
                        Text("AI counting unavailable — enter count manually")
                            .font(.subheadline)
                    }
                    .foregroundColor(.white)
                    .padding(12)
                    .frame(maxWidth: .infinity)
                    .background(Color.orange, in: RoundedRectangle(cornerRadius: 10))
                    .padding(.horizontal)
                }

                // Medium/Low confidence warning
                if let result, result.confidence != "high" {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.yellow)
                        Text("AI wasn't fully confident — please verify")
                            .font(.subheadline)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity)
                    .background(Color.yellow.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
                    .padding(.horizontal)
                }

                // AI notes
                if let notes = result?.notes, !notes.isEmpty {
                    Text("\"\(notes)\"")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .italic()
                        .padding(.horizontal)
                }

                // Count + stepper
                VStack(spacing: 8) {
                    Text("Log Count")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    HStack(spacing: 24) {
                        Button(action: { if adjustedCount > 0 { adjustedCount -= 1 } }) {
                            Image(systemName: "minus.circle.fill")
                                .font(.system(size: 36))
                                .foregroundColor(.accentColor)
                        }
                        Text("\(adjustedCount)")
                            .font(.system(size: 56, weight: .bold, design: .rounded))
                            .frame(minWidth: 80)
                            .contentTransition(.numericText())
                        Button(action: { adjustedCount += 1 }) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 36))
                                .foregroundColor(.accentColor)
                        }
                    }
                }
                .padding()
                .background(.secondarySystemBackground, in: RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal)

                // Previous snapshot delta
                deltaView

                // Save button
                Button(action: save) {
                    if isSaving {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Text("Save Snapshot")
                            .font(.headline)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 14))
                .foregroundColor(.white)
                .padding(.horizontal)
                .disabled(isSaving)

                // Retake
                Button("Retake Photo", action: onRetake)
                    .foregroundColor(.secondary)
                    .padding(.bottom, 20)
            }
            .padding(.top, 20)
        }
        .background(Color(.systemBackground))
        .onAppear {
            adjustedCount = result?.count ?? pile.currentLogCount
        }
    }

    @ViewBuilder
    private var deltaView: some View {
        if let previous = pile.latestSnapshot {
            let delta = previous.logCount - adjustedCount
            if delta != 0 {
                let ago = previous.takenAt.formatted(.relative(presentation: .named))
                HStack {
                    Image(systemName: delta > 0 ? "flame.fill" : "arrow.up")
                        .foregroundColor(delta > 0 ? .orange : .green)
                    Text(delta > 0
                         ? "You've burned ~\(delta) logs since your snapshot \(ago)"
                         : "Added ~\(abs(delta)) logs since \(ago)")
                        .font(.subheadline)
                }
                .padding(12)
                .background(Color.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
                .padding(.horizontal)
            }
        }
    }

    private var confidenceBadge: some View {
        let conf = result?.confidence ?? "low"
        let (label, color): (String, Color) = switch conf {
        case "high":   ("High Confidence", .green)
        case "medium": ("Medium Confidence", .yellow)
        default:       ("Low Confidence", .red)
        }
        return Text(label)
            .font(.caption2)
            .fontWeight(.semibold)
            .foregroundColor(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color, in: Capsule())
    }

    private func save() {
        isSaving = true
        let isManual = isOffline || adjustedCount != (result?.count ?? adjustedCount)
        let photoPath = savePhoto()

        let snapshot = Snapshot(
            photoPath: photoPath,
            logCount: adjustedCount,
            confidence: result?.confidence ?? "low",
            aiNotes: result?.notes,
            manuallyAdjusted: isManual,
            pile: pile
        )
        context.insert(snapshot)
        pile.snapshots.append(snapshot)

        // Update widget data
        let burnRate = BurnRateCalculator.burnRate(snapshots: pile.sortedSnapshots)
        let days = burnRate.flatMap { BurnRateCalculator.daysRemaining(currentCount: adjustedCount, burnRate: $0) }
        AppGroupStore.save(WidgetData(
            pileName: pile.name,
            logCount: adjustedCount,
            daysRemaining: days,
            updatedAt: .now
        ))

        onSave(snapshot)
    }

    private func savePhoto() -> String {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let filename = "\(UUID().uuidString).jpg"
        let url = docs.appendingPathComponent(filename)
        let data = image.jpegData(compressionQuality: 0.8) ?? Data()
        try? data.write(to: url)
        return url.path
    }
}
