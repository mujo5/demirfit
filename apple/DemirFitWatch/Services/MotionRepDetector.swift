import CoreMotion
import DemirFitCore
import Foundation

@MainActor
public final class MotionRepDetector: ObservableObject {
    public static let shared = MotionRepDetector()

    private let motionManager = CMMotionManager()
    private let analyzer = RepCadenceAnalyzer()

    @Published public var isTracking = false
    @Published public var snapshot = RepCadenceSnapshot()

    public func startSetTracking() {
        guard motionManager.isDeviceMotionAvailable else { return }
        analyzer.reset()
        snapshot = RepCadenceSnapshot()
        isTracking = true

        motionManager.deviceMotionUpdateInterval = 1.0 / 50.0
        motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self, let motion else { return }
            let ua = motion.userAcceleration
            // Primary vertical/forward axis combined smoothly
            let mag = ua.y + ua.z * 0.6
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
