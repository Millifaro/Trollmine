import Foundation

final class ProfileStore {
    private let cacheDirectory: URL

    init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        cacheDirectory = caches.appendingPathComponent("trollmine_profiles", isDirectory: true)
    }

    func prepareProfile(for device: DeviceInfo) async -> Bool {
        try? FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
        // Hook for remote signed profile fetch or local bundled offsets.
        return false
    }
}
