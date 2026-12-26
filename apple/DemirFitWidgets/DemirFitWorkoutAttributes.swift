import ActivityKit
import Foundation

public struct DemirFitWorkoutAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        public var exerciseName: String
        public var setSummary: String
        public var setupHint: String
        public var restEndDate: Date?
        public var heartRateBpm: Int

        public init(
            exerciseName: String,
            setSummary: String,
            setupHint: String,
            restEndDate: Date? = nil,
            heartRateBpm: Int = 132
        ) {
            self.exerciseName = exerciseName
            self.setSummary = setSummary
            self.setupHint = setupHint
            self.restEndDate = restEndDate
            self.heartRateBpm = heartRateBpm
        }
    }

    public var workoutName: String

    public init(workoutName: String) {
        self.workoutName = workoutName
    }
}
