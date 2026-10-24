import SwiftUI

/// The shipped detector's measured scores (app/Models/export.json: round 5, models/hooper_m_1280_r5mini.pt,
/// held-out test set of 221 images never trained on, scored on the Spark). Update after `make app-model`.
enum ModelCard {
    static let round = 5
    static let name = "HooperGPT detector, round \(round)"
    static let model = "YOLO26m, 1280 px, on-device Core ML"
    static let testSet = "221 held-out test images, never trained on"
    static let map50 = 0.918
    static let map50to95 = 0.630

    struct ClassScore: Identifiable {
        let id: String
        let precision: Double
        let recall: Double
        let map50: Double
    }

    static let classes = [
        ClassScore(id: "Player", precision: 0.904, recall: 0.947, map50: 0.972),
        ClassScore(id: "Ball", precision: 0.856, recall: 0.739, map50: 0.766),
        ClassScore(id: "Hoop", precision: 0.962, recall: 0.957, map50: 0.983),
        ClassScore(id: "Referee", precision: 0.890, recall: 0.912, map50: 0.950),
    ]
}

struct ModelCardView: View {
    private func pct(_ v: Double) -> String { String(format: "%.1f%%", v * 100) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(ModelCard.name).font(.system(.headline, design: .rounded))
                    Text(ModelCard.model).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text(pct(ModelCard.map50))
                        .font(.system(size: 26, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(Theme.accent)
                    Text("mAP50").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                }
            }
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                GridRow {
                    Text("").gridColumnAlignment(.leading)
                    Text("Precision"); Text("Recall"); Text("mAP50")
                }
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                ForEach(ModelCard.classes) { c in
                    GridRow {
                        Text(c.id).font(.subheadline.weight(.medium))
                        Text(pct(c.precision)); Text(pct(c.recall)); Text(pct(c.map50))
                    }
                    .font(.subheadline.monospacedDigit())
                }
            }
            Text(ModelCard.testSet).font(.caption2).foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}
