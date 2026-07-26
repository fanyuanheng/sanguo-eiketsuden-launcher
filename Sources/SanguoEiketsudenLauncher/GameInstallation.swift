import CryptoKit
import Foundation

struct GameReleaseFingerprint: Equatable {
    let requiredFiles: [String]
    let sha256ByFile: [String: String]

    static let supportedTraditionalChineseRelease = GameReleaseFingerprint(
        requiredFiles: [
            "REKO3.COM",
            "SBOPL2.COM",
            "GRPDRV.EXE",
            "TFDED.COM",
            "OPEN.EXE",
            "MAIN.EXE",
            "END.EXE",
            "ZIKU.16P",
        ],
        sha256ByFile: [
            "REKO3.COM": "15ab96b5e74368b2b1a95c79c92c1bba1fdd787e054ce7592865a275fe66e3fa",
            "SBOPL2.COM": "41143882e1a229ec4bd72902e00267056e9af601f966b347196ecd7e04f3a530",
            "GRPDRV.EXE": "bf9d3c82dcf347aaa1bac6dbb62143002f55b74a04fed46cc01a0fb6ed59064c",
            "TFDED.COM": "57db61a49d4a1ca525d14aca210457c57ec2c2caf04d58b99f4a51e053762371",
            "OPEN.EXE": "8a9703e78232ba3748045b871d043fb35f0a67e847e83b7ce51f183c205254b1",
            "MAIN.EXE": "45e0b40b34943b3dbf05266d5a5fbdbeb2d8498c85e5a4a98082a040420c1aa5",
            "END.EXE": "3da89e8e735e2bbca43bb6eda6b370b117140f0cfe0989710098ca88ab8e4aeb",
        ]
    )
}

struct GameInstallation {
    enum InstallationError: LocalizedError, Equatable {
        case missingSource
        case incompleteSource(String)
        case unsupportedRelease(String)
        case incompleteCopy(String)

        var errorDescription: String? {
            switch self {
            case .missingSource:
                return "此本機版本缺少原始 SGYJ 資料夾。"
            case .incompleteSource(let name):
                return "原始 SGYJ 資料夾缺少 \(name)。"
            case .unsupportedRelease(let name):
                return "\(name) 與支援的繁體中文版不符。"
            case .incompleteCopy(let name):
                return "私人遊戲副本缺少或已變更 \(name)。"
            }
        }
    }

    static let supportFolderName = "Sanguo Eiketsuden Wrapper"
    static let gameFolderName = "SGYJ"
    static let launchCycles = 25_000

    let fileManager: FileManager
    let fingerprint: GameReleaseFingerprint

    init(
        fileManager: FileManager = .default,
        fingerprint: GameReleaseFingerprint = .supportedTraditionalChineseRelease
    ) {
        self.fileManager = fileManager
        self.fingerprint = fingerprint
    }

    func prepare(
        sourceURL: URL,
        applicationSupportURL: URL
    ) throws -> URL {
        var isDirectory: ObjCBool = false
        guard fileManager.fileExists(
            atPath: sourceURL.path,
            isDirectory: &isDirectory
        ), isDirectory.boolValue else {
            throw InstallationError.missingSource
        }

        try validate(
            sourceURL,
            missingError: InstallationError.incompleteSource,
            hashError: InstallationError.unsupportedRelease
        )

        let wrapperURL = applicationSupportURL.appendingPathComponent(
            Self.supportFolderName,
            isDirectory: true
        )
        let gameURL = wrapperURL.appendingPathComponent(
            Self.gameFolderName,
            isDirectory: true
        )

        if !fileManager.fileExists(atPath: gameURL.path) {
            try fileManager.createDirectory(
                at: wrapperURL,
                withIntermediateDirectories: true
            )
            try fileManager.copyItem(at: sourceURL, to: gameURL)
        }

        try validate(
            gameURL,
            missingError: InstallationError.incompleteCopy,
            hashError: InstallationError.incompleteCopy
        )
        return gameURL
    }

    static func dosBoxArguments(
        gameURL: URL,
        fullscreen: Bool
    ) -> [String] {
        let escapedPath = gameURL.path.replacingOccurrences(
            of: "\"",
            with: "\\\""
        )
        let quotedPath = "\"\(escapedPath)\""
        var arguments = [
            "--noprimaryconf",
            "--nolocalconf",
            "--set", "cpu_cycles=\(launchCycles)",
            "--set", "aspect=true",
            "--set", "integer_scaling=auto",
        ]
        if fullscreen {
            arguments.append("--fullscreen")
        }
        arguments.append(contentsOf: [
            "--exit",
            "-c", "mount a \(quotedPath) -t floppy",
            "-c", "mount b \(quotedPath) -t floppy",
            "-c", "a:",
            "-c", "REKO3.COM",
        ])
        return arguments
    }

    private func validate(
        _ directory: URL,
        missingError: (String) -> InstallationError,
        hashError: (String) -> InstallationError
    ) throws {
        for name in fingerprint.requiredFiles {
            let fileURL = directory.appendingPathComponent(name)
            guard fileManager.fileExists(atPath: fileURL.path) else {
                throw missingError(name)
            }
        }

        for (name, expectedHash) in fingerprint.sha256ByFile {
            let fileURL = directory.appendingPathComponent(name)
            let data = try Data(contentsOf: fileURL, options: .mappedIfSafe)
            let hash = SHA256.hash(data: data)
                .map { String(format: "%02x", $0) }
                .joined()
            guard hash == expectedHash else {
                throw hashError(name)
            }
        }
    }
}
