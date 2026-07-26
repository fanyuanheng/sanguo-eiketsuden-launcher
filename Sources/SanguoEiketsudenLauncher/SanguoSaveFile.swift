import Foundation

struct SanguoUnitClass: Identifiable, Equatable {
    let id: Int
    let traditionalName: String
    let englishName: String
    let baseTroops: Int
    let troopGrowth: Int

    var codeLabel: String {
        String(format: "%02X", id)
    }

    func maximumTroops(at level: Int) -> Int {
        baseTroops + (max(1, level) - 1) * troopGrowth
    }
}

enum SanguoClassCatalogue {
    static let options: [SanguoUnitClass] = [
        .init(id: 0x00, traditionalName: "短兵", englishName: "Short Infantry", baseTroops: 500, troopGrowth: 50),
        .init(id: 0x01, traditionalName: "長兵", englishName: "Long Infantry", baseTroops: 500, troopGrowth: 50),
        .init(id: 0x02, traditionalName: "戰車", englishName: "Chariot", baseTroops: 500, troopGrowth: 50),
        .init(id: 0x03, traditionalName: "弓兵", englishName: "Archer", baseTroops: 500, troopGrowth: 40),
        .init(id: 0x04, traditionalName: "連弩兵", englishName: "Crossbowman", baseTroops: 500, troopGrowth: 40),
        .init(id: 0x05, traditionalName: "發石車", englishName: "Stone Artillery", baseTroops: 500, troopGrowth: 40),
        .init(id: 0x06, traditionalName: "輕騎兵", englishName: "Light Cavalry", baseTroops: 500, troopGrowth: 60),
        .init(id: 0x07, traditionalName: "重騎兵", englishName: "Heavy Cavalry", baseTroops: 500, troopGrowth: 60),
        .init(id: 0x08, traditionalName: "近衛隊", englishName: "Imperial Guard", baseTroops: 500, troopGrowth: 60),
        .init(id: 0x09, traditionalName: "山賊", englishName: "Bandit", baseTroops: 800, troopGrowth: 40),
        .init(id: 0x0A, traditionalName: "惡賊", englishName: "Brigand", baseTroops: 800, troopGrowth: 40),
        .init(id: 0x0B, traditionalName: "義賊", englishName: "Outlaw Hero", baseTroops: 800, troopGrowth: 40),
        .init(id: 0x0C, traditionalName: "軍樂隊", englishName: "Military Band", baseTroops: 300, troopGrowth: 40),
        .init(id: 0x0D, traditionalName: "猛獸兵團", englishName: "Beast Corps", baseTroops: 400, troopGrowth: 50),
        .init(id: 0x0E, traditionalName: "武術家隊", englishName: "Martial Artists", baseTroops: 600, troopGrowth: 50),
        .init(id: 0x0F, traditionalName: "妖術師", englishName: "Strategist", baseTroops: 300, troopGrowth: 50),
        .init(id: 0x10, traditionalName: "異民族", englishName: "Tribal Warriors", baseTroops: 700, troopGrowth: 60),
        .init(id: 0x11, traditionalName: "民眾", englishName: "Militia", baseTroops: 500, troopGrowth: 50),
        .init(id: 0x12, traditionalName: "運輸隊", englishName: "Supply Corps", baseTroops: 300, troopGrowth: 40),
    ]

    static func unitClass(code: Int) -> SanguoUnitClass? {
        options.first { $0.id == code }
    }

    static func options(forCharacter index: Int) -> [SanguoUnitClass] {
        // Liu Bei uses a special hard-coded battle appearance. Contemporary
        // editor documentation limits safe changes to his infantry line.
        index == 0 ? Array(options.prefix(3)) : options
    }
}

struct SanguoSaveCharacter: Equatable {
    let index: Int
    let factionCode: Int
    let leaderMarker: Int
    var troopCount: Int
    var classCode: Int
    var level: Int
    var experience: Int
    let items: [Int]

    var unitClass: SanguoUnitClass? {
        SanguoClassCatalogue.unitClass(code: classCode)
    }

    var maximumTroops: Int {
        unitClass?.maximumTroops(at: level) ?? troopCount
    }
}

struct SanguoSaveFile {
    enum SaveError: LocalizedError, Equatable {
        case wrongLength(Int)
        case wrongFormat
        case invalidCharacter(Int)
        case invalidLevel(Int)
        case invalidExperience(Int)
        case invalidClass(Int)
        case invalidItemCode(Int)
        case invalidItemSlot(Int)
        case unsafeLiuBeiClass(Int)
        case unsafeMutation

        var errorDescription: String? {
            switch self {
            case .wrongLength(let length):
                return "不支援的 MSAVE 長度：\(length) 位元組。"
            case .wrongFormat:
                return "此檔案與支援的 MSAVE 格式不符。"
            case .invalidCharacter(let index):
                return "武將記錄 \(index) 超出已驗證名冊。"
            case .invalidLevel(let level):
                return "等級 \(level) 超出遊戲原有的 1 至 99 範圍。"
            case .invalidExperience(let experience):
                return "經驗值 \(experience) 超出 0 至 99 範圍。"
            case .invalidClass(let code):
                return String(format: "兵種 %02X 超出已驗證的 00–12 表格。", code)
            case .invalidItemCode(let code):
                return String(
                    format: "道具 %02X 超出已驗證的 00–3E 目錄。",
                    code
                )
            case .invalidItemSlot(let slot):
                return "道具欄 \(slot + 1) 超出已驗證的八格道具欄。"
            case .unsafeLiuBeiClass:
                return "劉備只能使用短兵、長兵或戰車；其他兵種可能使原版遊戲當機。"
            case .unsafeMutation:
                return "待套用存檔包含已驗證武將欄位以外的變更。"
            }
        }
    }

    static let expectedLength = 0x2255
    static let characterTableOffset = 0x695
    static let characterRecordSize = 18
    static let characterCount = 384
    static let troopOffset = 5
    static let classOffset = 7
    static let levelOffset = 8
    static let experienceOffset = 9
    static let itemOffset = 10
    static let itemSlotCount = 8
    static let emptyItemCode = 0xFF

    let originalData: Data
    private(set) var data: Data

    init(data: Data) throws {
        guard data.count == Self.expectedLength else {
            throw SaveError.wrongLength(data.count)
        }
        let finalRecordEnd = Self.characterTableOffset
            + Self.characterCount * Self.characterRecordSize
        guard finalRecordEnd <= data.count else {
            throw SaveError.wrongFormat
        }

        for index in 0..<Self.characterCount {
            let offset = Self.characterTableOffset
                + index * Self.characterRecordSize
            let faction = Int(data[offset])
            let signature = Array(data[(offset + 2)...(offset + 4)])
            let itemStart = offset + Self.itemOffset
            let items = data[itemStart..<(itemStart + Self.itemSlotCount)]
            let validItems = items.allSatisfy { code in
                Int(code) == Self.emptyItemCode
                    || SanguoItemCatalogue.validCodeRange.contains(Int(code))
            }
            let validSignature = signature == [0, 0, 100]
                || signature == [0, 0, 0]
            guard (0x80...0x8E).contains(faction),
                  validSignature,
                  SanguoClassCatalogue.unitClass(code: Int(data[offset + 7])) != nil,
                  (1...99).contains(Int(data[offset + 8])),
                  (0...99).contains(Int(data[offset + 9])),
                  validItems
            else {
                throw SaveError.wrongFormat
            }
        }

        originalData = data
        self.data = data
    }

    var changedOffsets: [Int] {
        data.indices.filter { data[$0] != originalData[$0] }
    }

    var pendingByteCount: Int {
        changedOffsets.count
    }

    func character(index: Int) -> SanguoSaveCharacter? {
        guard (0..<Self.characterCount).contains(index) else { return nil }
        let offset = recordOffset(index)
        let itemStart = offset + Self.itemOffset
        let itemCodes = data[
            itemStart..<(itemStart + Self.itemSlotCount)
        ].map(Int.init)
        return SanguoSaveCharacter(
            index: index,
            factionCode: Int(data[offset]),
            leaderMarker: Int(data[offset + 1]),
            troopCount: readUInt16(at: offset + Self.troopOffset),
            classCode: Int(data[offset + Self.classOffset]),
            level: Int(data[offset + Self.levelOffset]),
            experience: Int(data[offset + Self.experienceOffset]),
            items: itemCodes
        )
    }

    mutating func setLevel(_ level: Int, for index: Int) throws {
        guard (1...99).contains(level) else {
            throw SaveError.invalidLevel(level)
        }
        guard var character = character(index: index) else {
            throw SaveError.invalidCharacter(index)
        }
        character.level = level
        let offset = recordOffset(index)
        data[offset + Self.levelOffset] = UInt8(level)
        writeUInt16(character.maximumTroops, at: offset + Self.troopOffset)
    }

    mutating func setExperience(_ experience: Int, for index: Int) throws {
        guard (0...99).contains(experience) else {
            throw SaveError.invalidExperience(experience)
        }
        guard character(index: index) != nil else {
            throw SaveError.invalidCharacter(index)
        }
        data[recordOffset(index) + Self.experienceOffset] = UInt8(experience)
    }

    mutating func setClass(_ code: Int, for index: Int) throws {
        guard SanguoClassCatalogue.unitClass(code: code) != nil else {
            throw SaveError.invalidClass(code)
        }
        guard character(index: index) != nil else {
            throw SaveError.invalidCharacter(index)
        }
        if index == 0, !(0...2).contains(code) {
            throw SaveError.unsafeLiuBeiClass(code)
        }

        let offset = recordOffset(index)
        data[offset + Self.classOffset] = UInt8(code)
        guard let updated = character(index: index) else {
            throw SaveError.invalidCharacter(index)
        }
        writeUInt16(updated.maximumTroops, at: offset + Self.troopOffset)
    }

    mutating func setItem(
        _ code: Int?,
        slot: Int,
        for index: Int
    ) throws {
        guard (0..<Self.itemSlotCount).contains(slot) else {
            throw SaveError.invalidItemSlot(slot)
        }
        if let code, !SanguoItemCatalogue.validCodeRange.contains(code) {
            throw SaveError.invalidItemCode(code)
        }
        guard character(index: index) != nil else {
            throw SaveError.invalidCharacter(index)
        }

        data[
            recordOffset(index) + Self.itemOffset + slot
        ] = UInt8(code ?? Self.emptyItemCode)
    }

    func changedCharacterIndices() -> Set<Int> {
        Set(changedOffsets.compactMap { offset in
            let relative = offset - Self.characterTableOffset
            guard relative >= 0 else { return nil }
            let index = relative / Self.characterRecordSize
            return index < Self.characterCount ? index : nil
        })
    }

    func validatePendingChanges() throws {
        for offset in changedOffsets {
            let relative = offset - Self.characterTableOffset
            guard relative >= 0 else {
                throw SaveError.unsafeMutation
            }
            let field = relative % Self.characterRecordSize
            let index = relative / Self.characterRecordSize
            let itemRange = Self.itemOffset..<(Self.itemOffset + Self.itemSlotCount)
            let isVerifiedField = (Self.troopOffset...(Self.troopOffset + 1))
                .contains(field)
                || field == Self.classOffset
                || field == Self.levelOffset
                || field == Self.experienceOffset
                || itemRange.contains(field)
            guard index < Self.characterCount, isVerifiedField else {
                throw SaveError.unsafeMutation
            }
        }
    }

    private func recordOffset(_ index: Int) -> Int {
        Self.characterTableOffset + index * Self.characterRecordSize
    }

    private func readUInt16(at offset: Int) -> Int {
        Int(data[offset]) | Int(data[offset + 1]) << 8
    }

    private mutating func writeUInt16(_ value: Int, at offset: Int) {
        data[offset] = UInt8(value & 0xFF)
        data[offset + 1] = UInt8((value >> 8) & 0xFF)
    }
}
