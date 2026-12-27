import DemirFitCore
import SwiftUI
import WidgetKit

struct DemirFitComplicationEntry: TimelineEntry {
    let date: Date
    let gymName: String
    let nextDayTitle: String
    let weeklyWorkouts: Int
    let readinessScore: Int?
    let isClosedToday: Bool
}

struct DemirFitComplicationProvider: TimelineProvider {
    func placeholder(in context: Context) -> DemirFitComplicationEntry {
        DemirFitComplicationEntry(
            date: Date(),
            gymName: "Berlika",
            nextDayTitle: "Üst Vücut A",
            weeklyWorkouts: 3,
            readinessScore: 82,
            isClosedToday: false
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (DemirFitComplicationEntry) -> Void) {
        if let snap = WatchComplicationSnapshot.load() {
            completion(DemirFitComplicationEntry(
                date: Date(),
                gymName: snap.gymName,
                nextDayTitle: snap.nextDayTitle,
                weeklyWorkouts: snap.weeklyWorkouts,
                readinessScore: snap.readinessScore,
                isClosedToday: snap.isClosedToday
            ))
        } else {
            completion(placeholder(in: context))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DemirFitComplicationEntry>) -> Void) {
        let entry: DemirFitComplicationEntry
        if let snap = WatchComplicationSnapshot.load() {
            entry = DemirFitComplicationEntry(
                date: Date(),
                gymName: snap.gymName,
                nextDayTitle: snap.nextDayTitle,
                weeklyWorkouts: snap.weeklyWorkouts,
                readinessScore: snap.readinessScore,
                isClosedToday: snap.isClosedToday
            )
        } else {
            entry = DemirFitComplicationEntry(
                date: Date(),
                gymName: "Berlika",
                nextDayTitle: "Üst Vücut A",
                weeklyWorkouts: 0,
                readinessScore: nil,
                isClosedToday: Calendar.current.component(.weekday, from: Date()) == 2
            )
        }
        let nextUpdate = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }
}

struct DemirFitComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DemirFitComplicationEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: Double(entry.weeklyWorkouts), in: 0...4) {
                Image(systemName: "dumbbell.fill")
            } currentValueLabel: {
                Text("\(entry.weeklyWorkouts)")
            }
            .gaugeStyle(.accessoryCircular)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("DemirFit · \(entry.gymName)")
                    .font(.caption2.bold())
                    .foregroundStyle(.green)
                Text(entry.isClosedToday ? "Pazartesi Kapalı" : entry.nextDayTitle)
                    .font(.caption.bold())
                    .lineLimit(1)
                if let score = entry.readinessScore {
                    Text("Hafta: \(entry.weeklyWorkouts)/4 · Hazır \(score)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Hafta: \(entry.weeklyWorkouts)/4 gün")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        case .accessoryInline:
            Text(entry.isClosedToday ? "Berlika Kapalı" : "DemirFit: \(entry.nextDayTitle)")
        case .accessoryCorner:
            Text("\(entry.weeklyWorkouts)/4")
                .font(.headline.monospacedDigit())
        default:
            Text("DemirFit")
        }
    }
}

@main
struct DemirFitWatchWidgets: Widget {
    let kind: String = "DemirFitWatchWidgets"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DemirFitComplicationProvider()) { entry in
            DemirFitComplicationView(entry: entry)
                .containerBackground(.black, for: .widget)
        }
        .configurationDisplayName("DemirFit Antrenman")
        .description("Berlika sıradaki antrenman gününü, kapalı gün uyarısını ve haftalık seriyi saat yüzünde gösterir.")
        .supportedFamilies([
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline,
            .accessoryCorner
        ])
    }
}
