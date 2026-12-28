import Foundation

final class BootstrapManager {
    let rootlessPath = "/var/jb"

    func prepareEnvironment() -> Bool {
        // Hook for rootless bootstrap staging and tweak loader setup.
        return false
    }
}
