import CoreMotion
import DemirFitCore
import Foundation

@MainActor
public final class MotionRepDetector: ObservableObject {
    public static let shared = MotionRepDetector()

    private let motionManager = CMMotionManager()
    private let analyzer = RepCadenceAnalyzer()

    @Published public var isTracking = false
    @Published public var activeProfile: ExerciseMotionProfile = .verticalPress
    @Published public var snapshot = RepCadenceSnapshot()

    public func setProfile(_ profile: ExerciseMotionProfile) {
        activeProfile = profile
        analyzer.configure(profile: profile)
        snapshot = RepCadenceSnapshot()
    }

    public func startSetTracking() {
        guard motionManager.isDeviceMotionAvailable else { return }
        analyzer.reset()
        snapshot = RepCadenceSnapshot()
        isTracking = true

        motionManager.deviceMotionUpdateInterval = 1.0 / 50.0
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let motion else { return }
            let ua = motion.userAcceleration
            let rotX = motion.rotationRate.x
            let mag = self.activeProfile.project(ax: ua.x, ay: ua.y, az: ua.z, rotX: rotX)
            let next = self.analyzer.feedSample(magnitude: mag, timestamp: motion.timestamp)
            if next != self.snapshot {
                self.snapshot = next
            }
        }
    }

    public func stopSetTracking() {
        motionManager.stopDeviceMotionUpdates()
        isTracking = false
    }

    public func reset() {
        analyzer.reset()
        snapshot = RepCadenceSnapshot()
    }
}
