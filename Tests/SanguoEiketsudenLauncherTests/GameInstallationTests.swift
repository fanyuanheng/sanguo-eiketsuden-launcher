import CryptoKit
import Foundation
import Testing
@testable import SanguoEiketsudenLauncher

struct GameInstallationTests {
    @Test
    func preparesWritableCopyWithoutOverwritingExistingSaves() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }

        let installation = GameInstallation(
            fileManager: fixture.fileManager,
            fingerprint: fixture.fingerprint
        )
        let gameURL = try installation.prepare(
            sourceURL: fixture.sourceURL,
            applicationSupportURL: fixture.supportURL
        )
        let saveURL = gameURL.appendingPathComponent("MSAVE0.R3S")
        try Data("player progress".utf8).write(to: saveURL)

        let secondURL = try installation.prepare(
            sourceURL: fixture.sourceURL,
            applicationSupportURL: fixture.supportURL
        )

        #expect(gameURL == secondURL)
        #expect(
            try String(contentsOf: saveURL, encoding: .utf8)
                == "player progress"
        )
    }

    @Test
    func rejectsChangedReleaseFingerprint() throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        try Data("changed".utf8).write(
            to: fixture.sourceURL.appendingPathComponent("MAIN.EXE")
        )

        let installation = GameInstallation(
            fileManager: fixture.fileManager,
            fingerprint: fixture.fingerprint
        )

        #expect(throws: GameInstallation.InstallationError.self) {
            try installation.prepare(
                sourceURL: fixture.sourceURL,
                applicationSupportURL: fixture.supportURL
            )
        }
    }

    @Test
    func buildsDualDriveIsolatedDOSBoxArguments() {
        let gameURL = URL(fileURLWithPath: "/tmp/Sanguo Test/SGYJ")
        let arguments = GameInstallation.dosBoxArguments(
            gameURL: gameURL,
            fullscreen: false
        )

        #expect(arguments.contains("--noprimaryconf"))
        #expect(arguments.contains("--nolocalconf"))
        #expect(arguments.contains("cpu_cycles=25000"))
        #expect(arguments.contains("--exit"))
        #expect(
            arguments.contains(
                "mount a \"/tmp/Sanguo Test/SGYJ\" -t floppy"
            )
        )
        #expect(
            arguments.contains(
                "mount b \"/tmp/Sanguo Test/SGYJ\" -t floppy"
            )
        )
        #expect(arguments.suffix(2) == ["-c", "REKO3.COM"])
        #expect(!arguments.contains("--fullscreen"))
    }

    @Test
    func includesFullscreenOnlyWhenRequested() {
        let arguments = GameInstallation.dosBoxArguments(
            gameURL: URL(fileURLWithPath: "/tmp/SGYJ"),
            fullscreen: true
        )
        #expect(arguments.contains("--fullscreen"))
    }
}

private struct Fixture {
    let fileManager = FileManager.default
    let rootURL: URL
    let sourceURL: URL
    let supportURL: URL
    let fingerprint: GameReleaseFingerprint

    init() throws {
        rootURL = fileManager.temporaryDirectory.appendingPathComponent(
            UUID().uuidString,
            isDirectory: true
        )
        sourceURL = rootURL.appendingPathComponent(
            "Original",
            isDirectory: true
        )
        supportURL = rootURL.appendingPathComponent(
            "Support",
            isDirectory: true
        )
        try fileManager.createDirectory(
            at: sourceURL,
            withIntermediateDirectories: true
        )

        let files = [
            "REKO3.COM": "launcher",
            "MAIN.EXE": "game",
        ]
        for (name, contents) in files {
            try Data(contents.utf8).write(
                to: sourceURL.appendingPathComponent(name)
            )
        }
        fingerprint = GameReleaseFingerprint(
            requiredFiles: Array(files.keys),
            sha256ByFile: files.mapValues { contents in
                SHA256.hash(data: Data(contents.utf8))
                    .map { String(format: "%02x", $0) }
                    .joined()
            }
        )
    }

    func remove() {
        try? fileManager.removeItem(at: rootURL)
    }
}
