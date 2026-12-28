import Foundation
import CryptoKit

@_cdecl("lara_swift_ed25519_verify")
public func lara_swift_ed25519_verify(_ pub: UnsafePointer<UInt8>,
                                      _ msg: UnsafePointer<UInt8>,
                                      _ msgLen: Int,
                                      _ sig: UnsafePointer<UInt8>,
                                      _ sigLen: Int) -> Bool {
    guard sigLen == 64 else { return false }
    let keyData = Data(bytes: pub, count: 32)
    guard let key = try? Curve25519.Signing.PublicKey(rawRepresentation: keyData) else { return false }
    return key.isValidSignature(Data(bytes: sig, count: sigLen),
                                for: Data(bytes: msg, count: msgLen))
}

final class ProfileStore {
    private static let primaryBase = "https://lara-f2-profiles.pages.dev/v1"
    private static let fallbackBase = "https://lara-f2.pages.dev/v1"

    func prepareProfile(for device: DeviceInfo, log: (String) -> Void) async -> Bool {
        let machine = device.machine
        let build = device.osBuild

        var errBuf = [CChar](repeating: 0, count: 256)
        let loadedCached = machine.withCString { mPtr in
            build.withCString { bPtr in
                lara_profile_init(mPtr, bPtr)
            }
        }
        if loadedCached {
            log("Loaded verified cached profile")
            return true
        }

        let urls = [
            URL(string: "\(Self.primaryBase)/profile/\(machine)/\(build).json"),
            URL(string: "\(Self.fallbackBase)/profile/\(machine)/\(build).json")
        ].compactMap { $0 }

        for url in urls {
            do {
                let (data, response) = try await URLSession.shared.data(from: url)
                guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                    continue
                }
                let ok = data.withUnsafeBytes { rawBuf -> Bool in
                    guard let base = rawBuf.bindMemory(to: UInt8.self).baseAddress else { return false }
                    return machine.withCString { mPtr in
                        build.withCString { bPtr in
                            lara_profile_verify_signed_bytes(base, data.count, mPtr, bPtr, true, &errBuf, errBuf.count)
                        }
                    }
                }
                if ok {
                    if let cachedPtr = lara_profile_cached_path(machine, build) {
                        let cachedURL = URL(fileURLWithPath: String(cString: cachedPtr))
                        try? FileManager.default.createDirectory(at: cachedURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                        try? data.write(to: cachedURL, options: .atomic)
                    }
                    let ready = machine.withCString { mPtr in
                        build.withCString { bPtr in
                            lara_profile_init(mPtr, bPtr)
                        }
                    }
                    if ready {
                        log("Fetched and verified profile from \(url.host ?? "remote")")
                        return true
                    }
                    log("Profile invariants check failed")
                } else {
                    log("Profile verify failed: \(String(cString: errBuf))")
                }
            } catch {
                log("Fetch failed (\(url.host ?? "host")): \(error.localizedDescription)")
            }
        }

        return machine.withCString { mPtr in
            build.withCString { bPtr in
                lara_profile_init(mPtr, bPtr)
            }
        }
    }
}
