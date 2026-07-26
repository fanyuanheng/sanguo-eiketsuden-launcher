import Foundation
import Testing
@testable import SanguoEiketsudenLauncher

struct CampaignSnapshotTests {
    @Test
    func readsBig5CampaignDispatchAndEnumeratesSlots() throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appendingPathComponent(
            UUID().uuidString,
            isDirectory: true
        )
        defer { try? fileManager.removeItem(at: root) }
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)

        try writeBig5CString(
            "序章　群雄起兵討伐董卓",
            offset: 5,
            minimumSize: 128,
            to: root.appendingPathComponent("MSAVE0.R3S")
        )
        try writeBig5CString(
            "在汜水關與董卓的華雄軍交戰",
            offset: 0x3D6,
            minimumSize: 1_369,
            to: root.appendingPathComponent("ESAVE0.R3S")
        )
        try writeBig5CString(
            "第二章",
            offset: 5,
            minimumSize: 128,
            to: root.appendingPathComponent("MSAVE2.R3S")
        )

        let loaded = try CampaignSnapshot.load(gameURL: root)
        let snapshot = try #require(loaded)
        #expect(snapshot.slot == 0)
        #expect(snapshot.availableSlots == [0, 2])
        #expect(snapshot.chapterTitle == "序章　群雄起兵討伐董卓")
        #expect(snapshot.battleDescription == "在汜水關與董卓的華雄軍交戰")
    }

    @Test
    func returnsNilWhenNoNumberedMainSaveExists() throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appendingPathComponent(
            UUID().uuidString,
            isDirectory: true
        )
        defer { try? fileManager.removeItem(at: root) }
        try fileManager.createDirectory(at: root, withIntermediateDirectories: true)

        #expect(try CampaignSnapshot.load(gameURL: root) == nil)
    }

    private func writeBig5CString(
        _ string: String,
        offset: Int,
        minimumSize: Int,
        to url: URL
    ) throws {
        let encoded = try #require(
            string.data(using: CampaignSnapshot.big5Encoding)
        )
        var data = Data(repeating: 0, count: max(minimumSize, offset + encoded.count + 1))
        data.replaceSubrange(offset..<(offset + encoded.count), with: encoded)
        try data.write(to: url)
    }
}
