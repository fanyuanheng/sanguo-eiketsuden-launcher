import AppKit
import Foundation

enum LauncherPhase: Equatable {
    case ready
    case preparing
    case running
    case stopped
    case failed(String)
}

@MainActor
final class LauncherController: ObservableObject {
    @Published private(set) var phase: LauncherPhase = .preparing
    @Published private(set) var gameURL: URL?
    @Published private(set) var campaign: CampaignSnapshot?

    private var gameProcess: Process?

    var statusTitle: String {
        switch phase {
        case .ready:
            return "戰役已備妥"
        case .preparing:
            return "正在整備戰役"
        case .running:
            return "戰役進行中"
        case .stopped:
            return "戰役已結束"
        case .failed:
            return "整備需要處理"
        }
    }

    var statusDetail: String {
        switch phase {
        case .ready:
            return "將透過 DOSBox Staging 啟動原版 DOS 遊戲。"
        case .preparing:
            return "正在建立或檢查可寫入的私人遊戲副本。"
        case .running:
            return "所有存檔都保存在「應用程式支援」內，不會改動原始檔案。"
        case .stopped:
            return "已從磁碟重新載入最新戰況。"
        case .failed(let message):
            return message
        }
    }

    var canLaunch: Bool {
        phase != .preparing && phase != .running
    }

    var needsDOSBox: Bool {
        if case .failed(let message) = phase {
            return message.contains("DOSBox Staging")
        }
        return false
    }

    func prepareGameFiles() {
        guard gameURL == nil else { return }
        phase = .preparing
        do {
            let preparedURL = try preparedGameURL()
            gameURL = preparedURL
            campaign = try CampaignSnapshot.load(gameURL: preparedURL)
            phase = .ready
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    func launch(fullscreen: Bool) {
        guard canLaunch else { return }
        phase = .preparing

        do {
            let preparedURL = try gameURL ?? preparedGameURL()
            gameURL = preparedURL

            guard let executableURL = locateDOSBox() else {
                phase = .failed(
                    "請先將 DOSBox Staging 安裝到「應用程式」，再重新選擇「進入戰役」。"
                )
                return
            }

            let process = Process()
            process.executableURL = executableURL
            process.currentDirectoryURL = preparedURL
            process.arguments = GameInstallation.dosBoxArguments(
                gameURL: preparedURL,
                fullscreen: fullscreen
            )
            process.terminationHandler = { [weak self] process in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.gameProcess = nil
                    if process.terminationStatus == 0 {
                        self.refreshCampaign()
                        self.phase = .stopped
                    } else {
                        self.phase = .failed(
                            "DOSBox 已結束，錯誤代碼：\(process.terminationStatus)。"
                        )
                    }
                }
            }

            try process.run()
            gameProcess = process
            phase = .running
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    func refreshCampaign() {
        guard let gameURL else { return }
        do {
            campaign = try CampaignSnapshot.load(gameURL: gameURL)
        } catch {
            phase = .failed("無法重新載入最新戰況：\(error.localizedDescription)")
        }
    }

    func revealGameFiles() {
        guard let gameURL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([gameURL])
    }

    func openDOSBoxWebsite() {
        guard let url = URL(string: "https://www.dosbox-staging.org/") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    private func locateDOSBox() -> URL? {
        let fileManager = FileManager.default
        let knownPaths = [
            "/Applications/DOSBox Staging.app/Contents/MacOS/dosbox",
            "\(NSHomeDirectory())/Applications/DOSBox Staging.app/Contents/MacOS/dosbox",
        ]
        if let path = knownPaths.first(
            where: { fileManager.isExecutableFile(atPath: $0) }
        ) {
            return URL(fileURLWithPath: path)
        }
        guard let appURL = NSWorkspace.shared.urlForApplication(
            withBundleIdentifier: "io.github.dosbox-staging"
        ) else {
            return nil
        }
        let executableURL = appURL.appendingPathComponent(
            "Contents/MacOS/dosbox"
        )
        return fileManager.isExecutableFile(atPath: executableURL.path)
            ? executableURL
            : nil
    }

    private func preparedGameURL() throws -> URL {
        let sourceURL: URL
        if let override = ProcessInfo.processInfo.environment[
            "SANGUO_GAME_SOURCE"
        ] {
            sourceURL = URL(fileURLWithPath: override, isDirectory: true)
        } else if let resourceURL = Bundle.main.resourceURL {
            sourceURL = resourceURL.appendingPathComponent(
                GameInstallation.gameFolderName,
                isDirectory: true
            )
        } else {
            throw GameInstallation.InstallationError.missingSource
        }

        guard let supportURL = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try GameInstallation().prepare(
            sourceURL: sourceURL,
            applicationSupportURL: supportURL
        )
    }
}
