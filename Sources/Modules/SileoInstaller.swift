import Foundation
import UIKit

enum SileoInstaller {
    static let manifestURLString = "https://github.com/Millifaro/Trollmine/releases/download/sileo-latest/manifest.plist"

    @MainActor
    static func triggerOTAInstall() -> Bool {
        guard let encoded = manifestURLString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "itms-services://?action=download-manifest&url=\(encoded)") else {
            return false
        }
        UIApplication.shared.open(url, options: [:], completionHandler: nil)
        return true
    }
}
