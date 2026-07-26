import Foundation
import Testing
@testable import SanguoEiketsudenLauncher

struct SanguoSaveFileTests {
    @Test
    func parsesVerifiedEighteenByteCharacterRecords() throws {
        let save = try SanguoSaveFile(data: makeSaveFixture())
        let guanYu = try #require(save.character(index: 1))

        #expect(guanYu.factionCode == 0x80)
        #expect(guanYu.classCode == 0x06)
        #expect(guanYu.level == 1)
        #expect(guanYu.experience == 0)
        #expect(guanYu.troopCount == 500)
        #expect(guanYu.maximumTroops == 500)
        #expect(guanYu.items == [0x0C, 0x28, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF])
    }

    @Test
    func stagesOnlyVerifiedFieldsAndRecalculatesTroops() throws {
        var save = try SanguoSaveFile(data: makeSaveFixture())

        try save.setClass(0x0D, for: 1)
        try save.setLevel(20, for: 1)
        try save.setExperience(37, for: 1)
        try save.validatePendingChanges()

        let guanYu = try #require(save.character(index: 1))
        #expect(guanYu.classCode == 0x0D)
        #expect(guanYu.level == 20)
        #expect(guanYu.experience == 37)
        #expect(guanYu.troopCount == 1_350)
        #expect(
            save.changedOffsets.allSatisfy { offset in
                let field = (offset - SanguoSaveFile.characterTableOffset)
                    % SanguoSaveFile.characterRecordSize
                return (5...9).contains(field)
            }
        )
    }

    @Test
    func protectsLiuBeiHardCodedClassBoundary() throws {
        var save = try SanguoSaveFile(data: makeSaveFixture())

        #expect(throws: SanguoSaveFile.SaveError.self) {
            try save.setClass(0x0D, for: 0)
        }
        try save.setClass(0x02, for: 0)
        #expect(save.character(index: 0)?.classCode == 0x02)
    }

    @Test
    func decodesTheVerifiedSixtyThreeItemCatalogue() throws {
        let base = try SanguoBaseData(data: makeBaseDataFixture())

        #expect(base.itemCatalogue.items.count == 63)
        #expect(
            base.itemCatalogue.item(code: 0x00)?.traditionalName
                == "遁甲天書"
        )
        #expect(
            base.itemCatalogue.item(code: 0x0C)?.traditionalName
                == "青龍偃月刀"
        )
        #expect(
            base.itemCatalogue.item(code: 0x0F)?.traditionalName
                == "蛇矛"
        )
        #expect(
            base.itemCatalogue.item(code: 0x3E)?.traditionalName
                == "吳子兵法"
        )
    }

    @Test
    func stagesOnlyTheSelectedItemBytes() throws {
        var save = try SanguoSaveFile(data: makeSaveFixture())
        let itemStart = SanguoSaveFile.characterTableOffset
            + SanguoSaveFile.characterRecordSize
            + SanguoSaveFile.itemOffset

        try save.setItem(0x07, slot: 0, for: 1)
        try save.setItem(nil, slot: 1, for: 1)
        try save.validatePendingChanges()

        #expect(
            save.character(index: 1)?.items
                == [0x07, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]
        )
        #expect(save.changedOffsets == [itemStart, itemStart + 1])
        #expect(throws: SanguoSaveFile.SaveError.self) {
            try save.setItem(0x3F, slot: 0, for: 1)
        }
        #expect(throws: SanguoSaveFile.SaveError.self) {
            try save.setItem(0x00, slot: 8, for: 1)
        }
    }

    @Test
    func mapsNamesAndThreeBaseAttributesFromBakdata() throws {
        var base = try SanguoBaseData(data: makeBaseDataFixture())
        let liuBei = try #require(base.character(index: 0))

        #expect(liuBei.name == "劉備")
        #expect(liuBei.englishAlias == "Liu Bei")
        #expect(
            liuBei.attributes
                == SanguoBaseAttributes(
                    leadership: 91,
                    strength: 75,
                    intelligence: 64
                )
        )

        try base.setAttributes(
            .init(leadership: 99, strength: 98, intelligence: 97),
            for: 0
        )
        try base.validatePendingChanges()
        #expect(base.pendingByteCount == 3)
        #expect(base.character(index: 0)?.attributes.leadership == 99)
        #expect(base.character(index: 0)?.attributes.strength == 98)
        #expect(base.character(index: 0)?.attributes.intelligence == 97)
    }

    @Test @MainActor
    func controllerBacksUpWritesVerifiesAndRestoresBothFiles() throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appendingPathComponent(
            UUID().uuidString,
            isDirectory: true
        )
        let gameURL = root.appendingPathComponent("SGYJ", isDirectory: true)
        try fileManager.createDirectory(
            at: gameURL,
            withIntermediateDirectories: true
        )
        defer { try? fileManager.removeItem(at: root) }

        let saveURL = gameURL.appendingPathComponent("MSAVE0.R3S")
        let baseURL = gameURL.appendingPathComponent("BAKDATA.R3")
        try makeSaveFixture().write(to: saveURL)
        try makeBaseDataFixture().write(to: baseURL)

        let editor = SanguoSaveEditorController()
        editor.reload(gameURL: gameURL)
        editor.selectCharacter(1)
        editor.updateClass(0x0C)
        editor.updateItem(0x07, slot: 0)
        editor.updateAttributes { $0.leadership += 1 }
        editor.applyChanges(gameIsRunning: false)

        let writtenSave = try SanguoSaveFile(
            data: Data(contentsOf: saveURL)
        )
        let writtenBase = try SanguoBaseData(
            data: Data(contentsOf: baseURL)
        )
        #expect(writtenSave.character(index: 1)?.classCode == 0x0C)
        #expect(writtenSave.character(index: 1)?.items[0] == 0x07)
        #expect(writtenBase.character(index: 1)?.attributes.leadership == 51)
        #expect(editor.lastBackup != nil)

        editor.restoreLastBackup(gameIsRunning: false)
        let restoredSave = try SanguoSaveFile(
            data: Data(contentsOf: saveURL)
        )
        let restoredBase = try SanguoBaseData(
            data: Data(contentsOf: baseURL)
        )
        #expect(restoredSave.character(index: 1)?.classCode == 0x06)
        #expect(restoredSave.character(index: 1)?.items[0] == 0x0C)
        #expect(restoredBase.character(index: 1)?.attributes.leadership == 50)
    }
}

private func makeSaveFixture() -> Data {
    var data = Data(repeating: 0, count: SanguoSaveFile.expectedLength)
    for index in 0..<SanguoSaveFile.characterCount {
        let offset = SanguoSaveFile.characterTableOffset
            + index * SanguoSaveFile.characterRecordSize
        data[offset] = index < 3 ? 0x80 : 0x8E
        data[offset + 1] = index == 0 ? 0 : 2
        data[offset + 2] = 0
        data[offset + 3] = 0
        data[offset + 4] = 100
        data[offset + 5] = 0xF4
        data[offset + 6] = 0x01
        data[offset + 7] = index == 0 ? 0 : 6
        data[offset + 8] = 1
        data[offset + 9] = 0
        for itemOffset in 10..<18 {
            data[offset + itemOffset] = 0xFF
        }
    }
    let guanYuOffset = SanguoSaveFile.characterTableOffset
        + SanguoSaveFile.characterRecordSize
    data[guanYuOffset + SanguoSaveFile.itemOffset] = 0x0C
    data[guanYuOffset + SanguoSaveFile.itemOffset + 1] = 0x28
    let zhangFeiOffset = guanYuOffset + SanguoSaveFile.characterRecordSize
    data[zhangFeiOffset + SanguoSaveFile.itemOffset] = 0x0F
    return data
}

private func makeBaseDataFixture() -> Data {
    var data = Data(repeating: 0, count: SanguoBaseData.expectedLength)
    for code in SanguoItemCatalogue.validCodeRange {
        let offset = SanguoItemCatalogue.tableOffset
            + code * SanguoItemCatalogue.recordSize
        let name = Array(String(format: "I%02X", code).utf8)
        data.replaceSubrange(
            offset..<(offset + name.count),
            with: name
        )
        data[offset + SanguoItemCatalogue.categoryOffset] = 0x03
    }
    let itemSignatures: [(Int, [UInt8])] = [
        (0x00, [0xB9, 0x50, 0xA5, 0xD2, 0xA4, 0xD1, 0xAE, 0xD1]),
        (
            0x0C,
            [
                0xAB, 0x43, 0xC0, 0x73, 0xB0,
                0xB3, 0xA4, 0xEB, 0xA4, 0x4D,
            ]
        ),
        (0x0F, [0xB3, 0x44, 0xA5, 0xD9]),
        (
            0x3E,
            [
                0xA7, 0x64, 0xA4, 0x6C, 0xA7,
                0x4C, 0xAA, 0x6B,
            ]
        ),
    ]
    for (code, bytes) in itemSignatures {
        let offset = SanguoItemCatalogue.tableOffset
            + code * SanguoItemCatalogue.recordSize
        data.replaceSubrange(offset..<(offset + bytes.count), with: bytes)
    }

    let signatures: [(Int, [UInt8])] = [
        (0, [0xBC, 0x42, 0xB3, 0xC6]),
        (1, [0xC3, 0xF6, 0xA6, 0xD0]),
        (2, [0xB1, 0x69, 0xAD, 0xB8]),
        (53, [0xBB, 0xAF, 0xB6, 0xB3]),
        (125, [0xBD, 0xD1, 0xB8, 0xAF, 0xAB, 0x47]),
    ]
    for (index, bytes) in signatures {
        let offset = SanguoBaseData.characterTableOffset
            + index * SanguoBaseData.characterRecordSize
        data.replaceSubrange(offset..<(offset + bytes.count), with: bytes)
    }
    for index in 0..<SanguoBaseData.characterCount {
        let offset = SanguoBaseData.characterTableOffset
            + index * SanguoBaseData.characterRecordSize
        data[offset + SanguoBaseData.leadershipOffset] = 50
        data[offset + SanguoBaseData.strengthOffset] = 50
        data[offset + SanguoBaseData.intelligenceOffset] = 50
    }
    let liuBeiOffset = SanguoBaseData.characterTableOffset
    data[liuBeiOffset + SanguoBaseData.leadershipOffset] = 91
    data[liuBeiOffset + SanguoBaseData.strengthOffset] = 75
    data[liuBeiOffset + SanguoBaseData.intelligenceOffset] = 64
    return data
}
