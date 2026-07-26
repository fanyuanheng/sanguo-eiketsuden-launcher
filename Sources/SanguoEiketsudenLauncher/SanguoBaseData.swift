import Foundation

struct SanguoBaseAttributes: Equatable {
    var leadership: Int
    var strength: Int
    var intelligence: Int

    var isWithinNaturalLimits: Bool {
        (0...100).contains(leadership)
            && (0...100).contains(strength)
            && (0...100).contains(intelligence)
    }
}

struct SanguoCharacterIdentity: Equatable {
    let index: Int
    let name: String
    let englishAlias: String?
    var attributes: SanguoBaseAttributes
}

struct SanguoBaseData {
    enum BaseDataError: LocalizedError, Equatable {
        case wrongLength(Int)
        case wrongFormat
        case invalidCharacter(Int)
        case invalidAttributes
        case unsafeMutation

        var errorDescription: String? {
            switch self {
            case .wrongLength(let length):
                return "不支援的 BAKDATA 長度：\(length) 位元組。"
            case .wrongFormat:
                return "BAKDATA.R3 與支援的繁體中文版不符。"
            case .invalidCharacter(let index):
                return "武將 \(index) 超出已驗證名冊。"
            case .invalidAttributes:
                return "統率、武力與智力必須介於 0 至 100。"
            case .unsafeMutation:
                return "待套用的基礎資料包含三項已驗證能力以外的變更。"
            }
        }
    }

    static let expectedLength = 19_328
    static let characterTableOffset = 0x1100
    static let characterRecordSize = 21
    static let characterCount = 384
    static let nameByteCount = 6
    static let leadershipOffset = 17
    static let strengthOffset = 18
    static let intelligenceOffset = 19

    private static let releaseSignatures: [(index: Int, bytes: [UInt8])] = [
        (0, [0xBC, 0x42, 0xB3, 0xC6]),
        (1, [0xC3, 0xF6, 0xA6, 0xD0]),
        (2, [0xB1, 0x69, 0xAD, 0xB8]),
        (53, [0xBB, 0xAF, 0xB6, 0xB3]),
        (125, [0xBD, 0xD1, 0xB8, 0xAF, 0xAB, 0x47]),
    ]

    private static let englishAliases: [Int: String] = [
        0: "Liu Bei",
        1: "Guan Yu",
        2: "Zhang Fei",
        53: "Zhao Yun",
        125: "Zhuge Liang",
    ]

    let originalData: Data
    private(set) var data: Data
    let itemCatalogue: SanguoItemCatalogue

    init(data: Data) throws {
        guard data.count == Self.expectedLength else {
            throw BaseDataError.wrongLength(data.count)
        }
        for signature in Self.releaseSignatures {
            let offset = Self.characterTableOffset
                + signature.index * Self.characterRecordSize
            guard Array(data[offset..<(offset + signature.bytes.count)])
                    == signature.bytes
            else {
                throw BaseDataError.wrongFormat
            }
        }
        for index in 0..<Self.characterCount {
            let attributes = Self.attributes(in: data, index: index)
            guard attributes.isWithinNaturalLimits else {
                throw BaseDataError.wrongFormat
            }
        }
        let itemCatalogue: SanguoItemCatalogue
        do {
            itemCatalogue = try SanguoItemCatalogue(data: data)
        } catch {
            throw BaseDataError.wrongFormat
        }

        originalData = data
        self.data = data
        self.itemCatalogue = itemCatalogue
    }

    var pendingByteCount: Int {
        changedOffsets.count
    }

    var changedOffsets: [Int] {
        data.indices.filter { data[$0] != originalData[$0] }
    }

    func character(index: Int) -> SanguoCharacterIdentity? {
        guard (0..<Self.characterCount).contains(index) else { return nil }
        let offset = recordOffset(index)
        let nameData = data[offset..<(offset + Self.nameByteCount)]
        let bytes = nameData.prefix { $0 != 0 }
        let decoded = String(
            data: Data(bytes),
            encoding: CampaignSnapshot.big5Encoding
        )?.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = decoded?.isEmpty == false
            ? decoded!
            : String(format: "武將 %03d", index)
        return SanguoCharacterIdentity(
            index: index,
            name: name,
            englishAlias: Self.englishAliases[index],
            attributes: Self.attributes(in: data, index: index)
        )
    }

    mutating func setAttributes(
        _ attributes: SanguoBaseAttributes,
        for index: Int
    ) throws {
        guard (0..<Self.characterCount).contains(index) else {
            throw BaseDataError.invalidCharacter(index)
        }
        guard attributes.isWithinNaturalLimits else {
            throw BaseDataError.invalidAttributes
        }
        let offset = recordOffset(index)
        data[offset + Self.leadershipOffset] = UInt8(attributes.leadership)
        data[offset + Self.strengthOffset] = UInt8(attributes.strength)
        data[offset + Self.intelligenceOffset] = UInt8(attributes.intelligence)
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
                throw BaseDataError.unsafeMutation
            }
            let field = relative % Self.characterRecordSize
            let index = relative / Self.characterRecordSize
            guard index < Self.characterCount,
                  [
                    Self.leadershipOffset,
                    Self.strengthOffset,
                    Self.intelligenceOffset,
                  ].contains(field)
            else {
                throw BaseDataError.unsafeMutation
            }
        }
    }

    private func recordOffset(_ index: Int) -> Int {
        Self.characterTableOffset + index * Self.characterRecordSize
    }

    private static func attributes(
        in data: Data,
        index: Int
    ) -> SanguoBaseAttributes {
        let offset = characterTableOffset + index * characterRecordSize
        return SanguoBaseAttributes(
            leadership: Int(data[offset + leadershipOffset]),
            strength: Int(data[offset + strengthOffset]),
            intelligence: Int(data[offset + intelligenceOffset])
        )
    }
}
