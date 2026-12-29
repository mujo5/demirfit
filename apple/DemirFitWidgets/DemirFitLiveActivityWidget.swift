import ActivityKit
import SwiftUI
import WidgetKit

@main
struct DemirFitWidgetBundle: WidgetBundle {
    var body: some Widget {
        DemirFitLiveActivityWidget()
    }
}

struct DemirFitLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DemirFitWorkoutAttributes.self) { context in
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(context.attributes.workoutName)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Color(red: 0.063, green: 0.725, blue: 0.506))
                    Text(context.state.exerciseName)
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(context.state.setupHint)
                        .font(.caption2)
                        .foregroundStyle(.gray)
                        .lineLimit(1)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    if let restEnd = context.state.restEndDate, restEnd > Date() {
                        Text(timerInterval: Date()...restEnd, countsDown: true)
                            .font(.title3.monospacedDigit().bold())
                            .foregroundStyle(.orange)
                    } else {
                        Text(context.state.setSummary)
                            .font(.caption.monospacedDigit().bold())
                            .foregroundStyle(.white)
                    }
                    Label("\(context.state.heartRateBpm)", systemImage: "heart.fill")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.pink)
                }
            }
            .padding()
            .activityBackgroundTint(Color.black)
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.state.exerciseName)
                            .font(.caption.bold())
                            .lineLimit(1)
                        Text(context.state.setSummary)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Label("\(context.state.heartRateBpm)", systemImage: "heart.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.pink)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if let restEnd = context.state.restEndDate, restEnd > Date() {
                        HStack {
                            Image(systemName: "timer")
                                .foregroundStyle(.orange)
                            Text("Dinlenme:")
                                .font(.caption2)
                            Text(timerInterval: Date()...restEnd, countsDown: true)
                                .font(.caption.monospacedDigit().bold())
                                .foregroundStyle(.orange)
                        }
                    } else {
                        Text(context.state.setupHint)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            } compactLeading: {
                Image(systemName: "dumbbell.fill")
                    .foregroundStyle(Color(red: 0.063, green: 0.725, blue: 0.506))
            } compactTrailing: {
                if let restEnd = context.state.restEndDate, restEnd > Date() {
                    Text(timerInterval: Date()...restEnd, countsDown: true)
                        .font(.caption2.monospacedDigit().bold())
                        .foregroundStyle(.orange)
                } else {
                    Text("\(context.state.heartRateBpm)")
                        .font(.caption2.monospacedDigit().bold())
                        .foregroundStyle(.pink)
                }
            } minimal: {
                Image(systemName: "dumbbell.fill")
                    .foregroundStyle(Color(red: 0.063, green: 0.725, blue: 0.506))
            }
        }
    }
}
