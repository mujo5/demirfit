import Foundation
import UIKit

@MainActor
public final class MachinePhotoStore: ObservableObject {
    public static let shared = MachinePhotoStore()

    @Published public private(set) var photoExerciseIds: Set<String> = []

    private let folderURL: URL

    private init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        self.folderURL = docs.appendingPathComponent("MachinePhotos", isDirectory: true)
        try? FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        reloadIndex()
    }

    private func sanitizedFileName(for exerciseId: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let cleaned = exerciseId.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        return String(cleaned) + ".jpg"
    }

    private func fileURL(for exerciseId: String) -> URL {
        folderURL.appendingPathComponent(sanitizedFileName(for: exerciseId))
    }

    private func reloadIndex() {
        guard let files = try? FileManager.default.contentsOfDirectory(at: folderURL, includingPropertiesForKeys: nil) else {
            photoExerciseIds = []
            return
        }
        var ids = Set<String>()
        for url in files where url.pathExtension.lowercased() == "jpg" {
            ids.insert(url.deletingPathExtension().lastPathComponent)
        }
        photoExerciseIds = ids
    }

    private func sanitizedKey(for exerciseId: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        return String(exerciseId.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" })
    }

    public func hasPhoto(for exerciseId: String) -> Bool {
        photoExerciseIds.contains(sanitizedKey(for: exerciseId))
    }

    public func loadImage(for exerciseId: String) -> UIImage? {
        let url = fileURL(for: exerciseId)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    public func saveImageData(_ data: Data, for exerciseId: String) {
        guard let rawImage = UIImage(data: data) else { return }
        let resized = resizeIfNeeded(rawImage, maxDimension: 1024)
        guard let jpeg = resized.jpegData(compressionQuality: 0.78) else { return }
        try? FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        do {
            try jpeg.write(to: fileURL(for: exerciseId), options: .atomic)
            photoExerciseIds.insert(sanitizedKey(for: exerciseId))
        } catch {
            // Silently ignore write failures to avoid disrupting workout logging.
        }
    }

    public func deletePhoto(for exerciseId: String) {
        let url = fileURL(for: exerciseId)
        try? FileManager.default.removeItem(at: url)
        photoExerciseIds.remove(sanitizedKey(for: exerciseId))
    }

    private func resizeIfNeeded(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        let maxSide = max(size.width, size.height)
        guard maxSide > maxDimension, maxSide > 0 else { return image }
        let scale = maxDimension / maxSide
        let newSize = CGSize(width: round(size.width * scale), height: round(size.height * scale))
        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
