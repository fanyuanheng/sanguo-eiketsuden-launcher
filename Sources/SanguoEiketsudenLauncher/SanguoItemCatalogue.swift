import Foundation

struct SanguoItemDefinition: Identifiable, Equatable {
    let id: Int
    let traditionalName: String
    let valueCode: Int
    let effectCode: Int
    let categoryCode: Int

    var codeLabel: String {
        String(format: "%02X", id)
    }

    var categoryName: String {
        switch categoryCode {
        case 0x00: return "武器"
        case 0x01: return "兵種變更"
        case 0x02: return "攻擊策略書"
        case 0x03: return "補給道具"
        case 0x04: return "馬"
        case 0x05: return "防禦／輔助"
        default: return "未知"
        }
    }
}

struct SanguoItemCatalogue: Equatable {
    enum CatalogueError: LocalizedError, Equatable {
        case wrongFormat

        var errorDescription: String? {
            "BAKDATA.R3 不含已驗證的 63 項道具目錄。"
        }
    }

    static let tableOffset = 0x0D00
    static let recordSize = 16
    static let itemCount = 63
    static let nameByteCount = 13
    static let valueOffset = 13
    static let effectOffset = 14
    static let categoryOffset = 15
    static let validCodeRange = 0x00...0x3E

    let items: [SanguoItemDefinition]

    init(data: Data) throws {
        let tableEnd = Self.tableOffset + Self.itemCount * Self.recordSize
        guard tableEnd <= data.count else {
            throw CatalogueError.wrongFormat
        }

        for signature in Self.releaseSignatures {
            let offset = Self.tableOffset + signature.code * Self.recordSize
            guard Array(data[offset..<(offset + signature.bytes.count)])
                    == signature.bytes
            else {
                throw CatalogueError.wrongFormat
            }
        }

        var decodedItems: [SanguoItemDefinition] = []
        for code in Self.validCodeRange {
            let offset = Self.tableOffset + code * Self.recordSize
            let rawName = data[offset..<(offset + Self.nameByteCount)]
                .prefix { $0 != 0 }
            guard let name = String(
                data: Data(rawName),
                encoding: CampaignSnapshot.big5Encoding
            )?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !name.isEmpty,
                  (0x00...0x05).contains(
                    Int(data[offset + Self.categoryOffset])
                  )
            else {
                throw CatalogueError.wrongFormat
            }

            decodedItems.append(
                SanguoItemDefinition(
                    id: code,
                    traditionalName: name,
                    valueCode: Int(data[offset + Self.valueOffset]),
                    effectCode: Int(data[offset + Self.effectOffset]),
                    categoryCode: Int(data[offset + Self.categoryOffset])
                )
            )
        }

        guard decodedItems.count == Self.itemCount else {
            throw CatalogueError.wrongFormat
        }
        items = decodedItems
    }

    func item(code: Int) -> SanguoItemDefinition? {
        guard Self.validCodeRange.contains(code) else {
            return nil
        }
        return items[code]
    }

    private static let releaseSignatures: [
        (code: Int, bytes: [UInt8])
    ] = [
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
}
