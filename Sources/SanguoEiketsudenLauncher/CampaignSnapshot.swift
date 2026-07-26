import CoreFoundation
import Foundation

struct CampaignSnapshot: Equatable {
    let slot: Int
    let chapterTitle: String
    let battleDescription: String?
    let modifiedAt: Date?
    let availableSlots: [Int]

    static func load(
        gameURL: URL,
        fileManager: FileManager = .default
    ) throws -> CampaignSnapshot? {
        let names = try fileManager.contentsOfDirectory(atPath: gameURL.path)
        let slots = names.compactMap(saveSlot(from:)).sorted()
        guard let slot = slots.first else { return nil }

        let mainURL = gameURL.appendingPathComponent("MSAVE\(slot).R3S")
        let eventURL = gameURL.appendingPathComponent("ESAVE\(slot).R3S")
        let mainData = try Data(contentsOf: mainURL, options: .mappedIfSafe)
        guard let chapter = decodeCString(mainData, offset: 5) else {
            return nil
        }

        let battle: String?
        if fileManager.fileExists(atPath: eventURL.path) {
            let eventData = try Data(
                contentsOf: eventURL,
                options: .mappedIfSafe
            )
            battle = decodeCString(eventData, offset: 0x3D6)
        } else {
            battle = nil
        }

        let attributes = try? fileManager.attributesOfItem(atPath: mainURL.path)
        return CampaignSnapshot(
            slot: slot,
            chapterTitle: chapter,
            battleDescription: battle,
            modifiedAt: attributes?[.modificationDate] as? Date,
            availableSlots: slots
        )
    }

    static func decodeCString(_ data: Data, offset: Int) -> String? {
        guard offset >= 0, offset < data.count else { return nil }
        let tail = data[offset...]
        let bytes = tail.prefix { $0 != 0 }
        guard !bytes.isEmpty else { return nil }
        let decoded = String(
            data: Data(bytes),
            encoding: big5Encoding
        )?.trimmingCharacters(in: .whitespacesAndNewlines)
        return decoded?.isEmpty == false ? decoded : nil
    }

    private static func saveSlot(from name: String) -> Int? {
        let upper = name.uppercased()
        guard upper.hasPrefix("MSAVE"), upper.hasSuffix(".R3S") else {
            return nil
        }
        let start = upper.index(upper.startIndex, offsetBy: 5)
        let end = upper.index(upper.endIndex, offsetBy: -4)
        return Int(upper[start..<end])
    }

    static let big5Encoding = String.Encoding(
        rawValue: CFStringConvertEncodingToNSStringEncoding(
            CFStringEncoding(CFStringEncodings.big5.rawValue)
        )
    )
}
