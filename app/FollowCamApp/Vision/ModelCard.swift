import SwiftUI

/// The shipped detector's measured scores (app/Models/export.json: round 4, models/hooper_m_1280_clean100.pt,
/// held-out test set of 221 images never trained on). Update with `make app-model`.
enum ModelCard {
    static let name = "HooperGPT detector, round 4"
    static let model = "YOLO26m, 1280 px, on-device Core ML"
    static let testSet = "221 held-out test images, never trained on"
    static let map50 = 0.914
    static let map50to95 = 0.628

    struct ClassScore: Identifiable {
        let id: String
        let precision: Double
        let recall: Double
        let map50: Double
    }

    static let classes = [
        ClassScore(id: "Player", precision: 0.914, recall: 0.935, map50: 0.970),
        ClassScore(id: "Ball", precision: 0.904, recall: 0.748, map50: 0.753),
        ClassScore(id: "Hoop", precision: 0.967, recall: 0.963, map50: 0.985),
        ClassScore(id: "Referee", precision: 0.892, recall: 0.909, map50: 0.949),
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
