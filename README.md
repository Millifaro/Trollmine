# Trollmine

Минимальный скелет iOS semi-jailbreak / tweak-loader проекта без привязки к конкретному эксплойту.

## Структура

- `project.yml` — конфиг для XcodeGen (генерирует `Trollmine.xcodeproj` без ручной правки `.pbxproj`).
- `.github/workflows/build.yml` — сборка неподписанного `arm64e` IPA на GitHub Actions (`macos-15`).
- `Sources/App/` — точка входа SwiftUI (`TrollmineApp.swift`), минимальный UI (`ContentView.swift`), `Info.plist`, `Assets.xcassets` (иконка TrollStore) и bridging header.
- `Sources/Core/` — контракты под будущие бэкенды (`KernelRWProtocol.h`, `PostExploitProtocol.h`), `EngineCoordinator.swift` и `ProfileStore.swift`.
- `Sources/Modules/` — `BootstrapManager.swift` (уровень rootless-окружения и инъекции).

## Сборка локально (macOS)

```sh
brew install xcodegen
xcodegen generate
xcodebuild -project Trollmine.xcodeproj -scheme Trollmine -configuration Release -sdk iphoneos ARCHS=arm64e CODE_SIGNING_ALLOWED=NO
```
