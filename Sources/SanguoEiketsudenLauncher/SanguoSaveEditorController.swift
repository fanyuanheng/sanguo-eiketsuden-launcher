import Foundation

struct SanguoSaveSlotSummary: Identifiable {
    let id: Int
    let url: URL
    let modifiedAt: Date?
    let isValid: Bool

    var filename: String {
        url.lastPathComponent
    }
}

struct SanguoRosterCharacter: Identifiable, Equatable {
    let id: Int
    let name: String
    let englishAlias: String?
    let factionCode: Int
    let leaderMarker: Int
    let classCode: Int
    let level: Int
    let experience: Int
    let troopCount: Int
    let maximumTroops: Int
    let items: [Int]
    let attributes: SanguoBaseAttributes

    var isInLiuBeiForce: Bool {
        factionCode == 0x80
    }

    var factionLabel: String {
        switch factionCode {
        case 0x80: return "劉備軍"
        case 0x81: return "曹操軍"
        case 0x82: return "孫權軍"
        case 0x83: return "公孫瓚軍"
        case 0x84: return "袁紹軍"
        case 0x85: return "董卓軍"
        case 0x86: return "袁術軍"
        case 0x87: return "呂布軍"
        case 0x88: return "陶謙軍"
        case 0x89: return "劉表軍"
        case 0x8A: return "劉璋軍"
        case 0x8B: return "張魯軍"
        case 0x8C: return "馬騰軍"
        case 0x8D: return "孔融軍"
        default: return "未登場／已離隊"
        }
    }
}

struct SanguoEditorBackup {
    let slotID: Int
    let saveURL: URL
    let baseDataURL: URL
}

@MainActor
final class SanguoSaveEditorController: ObservableObject {
    @Published private(set) var slots: [SanguoSaveSlotSummary] = []
    @Published private(set) var save: SanguoSaveFile?
    @Published private(set) var baseData: SanguoBaseData?
    @Published var selectedSlot = 0
    @Published var selectedCharacterIndex: Int?
    @Published var searchText = ""
    @Published var alliedOnly = true
    @Published var changedOnly = false
    @Published private(set) var notice = "正在等待私人遊戲副本。"
    @Published private(set) var lastLoadedAt: Date?
    @Published private(set) var lastBackup: SanguoEditorBackup?

    private var gameURL: URL?

    var pendingByteCount: Int {
        (save?.pendingByteCount ?? 0) + (baseData?.pendingByteCount ?? 0)
    }

    var selectedCharacter: SanguoRosterCharacter? {
        guard let selectedCharacterIndex else { return nil }
        return rosterCharacter(index: selectedCharacterIndex)
    }

    var availableClassesForSelection: [SanguoUnitClass] {
        guard let selectedCharacterIndex else {
            return SanguoClassCatalogue.options
        }
        return SanguoClassCatalogue.options(
            forCharacter: selectedCharacterIndex
        )
    }

    var availableItems: [SanguoItemDefinition] {
        baseData?.itemCatalogue.items ?? []
    }

    var visibleCharacters: [SanguoRosterCharacter] {
        guard save != nil, baseData != nil else { return [] }
        let changed = (save?.changedCharacterIndices() ?? [])
            .union(baseData?.changedCharacterIndices() ?? [])
        let query = searchText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)

        return (0..<SanguoSaveFile.characterCount).compactMap { index in
            guard let character = rosterCharacter(index: index) else {
                return nil
            }
            if alliedOnly, !character.isInLiuBeiForce {
                return nil
            }
            if changedOnly, !changed.contains(index) {
                return nil
            }
            guard !query.isEmpty else { return character }
            let unitClass = SanguoClassCatalogue
                .unitClass(code: character.classCode)
            let itemNames = character.items.compactMap { code in
                baseData?.itemCatalogue.item(code: code)?.traditionalName
            }
            let searchable = ([
                character.name,
                character.englishAlias ?? "",
                character.factionLabel,
                unitClass?.traditionalName ?? "",
                unitClass?.englishName ?? "",
                String(index),
                String(format: "%03X", index),
            ] + itemNames).joined(separator: " ")
                .folding(
                    options: [.caseInsensitive, .diacriticInsensitive],
                    locale: .current
                )
            return searchable.contains(query) ? character : nil
        }
    }

    func reload(gameURL: URL) {
        self.gameURL = gameURL
        refreshSlotSummaries()
        if let newest = slots
            .filter(\.isValid)
            .max(by: {
                ($0.modifiedAt ?? .distantPast)
                    < ($1.modifiedAt ?? .distantPast)
            })
        {
            selectedSlot = newest.id
        }
        loadSelectedSlot()
    }

    func chooseSlot(_ index: Int) {
        guard pendingByteCount == 0 else {
            notice = "切換存檔前，請先套用或放棄待套用的變更。"
            return
        }
        selectedSlot = index
        loadSelectedSlot()
    }

    func selectCharacter(_ index: Int) {
        selectedCharacterIndex = index
    }

    func updateLevel(_ level: Int) {
        guard var save, let selectedCharacterIndex else { return }
        do {
            try save.setLevel(level, for: selectedCharacterIndex)
            self.save = save
            notice = "等級與最大兵力已列入待套用變更。"
        } catch {
            notice = error.localizedDescription
        }
    }

    func updateExperience(_ experience: Int) {
        guard var save, let selectedCharacterIndex else { return }
        do {
            try save.setExperience(experience, for: selectedCharacterIndex)
            self.save = save
            notice = "經驗值已列入待套用變更；磁碟上的存檔尚未改動。"
        } catch {
            notice = error.localizedDescription
        }
    }

    func updateClass(_ classCode: Int) {
        guard var save, let selectedCharacterIndex,
              let unitClass = SanguoClassCatalogue.unitClass(code: classCode)
        else {
            return
        }
        do {
            try save.setClass(classCode, for: selectedCharacterIndex)
            self.save = save
            notice = "兵種「\(unitClass.traditionalName)」已列入待套用變更，兵力也已重新計算。"
        } catch {
            notice = error.localizedDescription
        }
    }

    func updateItem(_ itemCode: Int?, slot: Int) {
        guard var save, let selectedCharacterIndex else { return }
        do {
            try save.setItem(
                itemCode,
                slot: slot,
                for: selectedCharacterIndex
            )
            self.save = save
            if let itemCode,
               let item = baseData?.itemCatalogue.item(code: itemCode)
            {
                notice = "道具欄 \(slot + 1) 已設為「\(item.traditionalName)」[\(item.codeLabel)]，等待套用。"
            } else {
                notice = "道具欄 \(slot + 1) 已清空，等待套用。"
            }
        } catch {
            notice = error.localizedDescription
        }
    }

    func updateAttributes(
        _ transform: (inout SanguoBaseAttributes) -> Void
    ) {
        guard var baseData, let selectedCharacterIndex,
              var attributes = baseData.character(
                index: selectedCharacterIndex
              )?.attributes
        else {
            return
        }
        transform(&attributes)
        do {
            try baseData.setAttributes(
                attributes,
                for: selectedCharacterIndex
            )
            self.baseData = baseData
            notice = "基礎能力已列入待套用變更，將影響所有存檔。"
        } catch {
            notice = error.localizedDescription
        }
    }

    func refreshFromDisk() {
        guard pendingByteCount == 0 else {
            notice = "重新載入前，請先套用或放棄待套用的變更。"
            return
        }
        loadSelectedSlot()
        if save != nil {
            notice = "已從磁碟重新載入最新私人存檔與基礎資料。"
        }
    }

    func revertChanges() {
        loadSelectedSlot()
        if save != nil {
            notice = "已放棄所有待套用變更。"
        }
    }

    func applyChanges(gameIsRunning: Bool) {
        guard !gameIsRunning else {
            notice = "請先結束 DOS 遊戲，再修改遊戲檔案。"
            return
        }
        guard let gameURL,
              let slot = slots.first(where: { $0.id == selectedSlot }),
              let save,
              let baseData,
              pendingByteCount > 0
        else {
            notice = "目前沒有可套用的變更。"
            return
        }

        let baseDataURL = gameURL.appendingPathComponent("BAKDATA.R3")
        let originalSaveData: Data
        let originalBaseData: Data
        do {
            try save.validatePendingChanges()
            try baseData.validatePendingChanges()
            originalSaveData = try Data(contentsOf: slot.url)
            originalBaseData = try Data(contentsOf: baseDataURL)
        } catch {
            notice = "驗證失敗：\(error.localizedDescription)"
            return
        }

        do {
            let fileManager = FileManager.default
            let backupDirectory = gameURL
                .deletingLastPathComponent()
                .appendingPathComponent("Save Backups", isDirectory: true)
            try fileManager.createDirectory(
                at: backupDirectory,
                withIntermediateDirectories: true
            )
            let stamp = Self.backupTimestamp.string(from: Date())
            let saveBackupURL = backupDirectory.appendingPathComponent(
                "\(slot.filename)-\(stamp).bak"
            )
            let baseBackupURL = backupDirectory.appendingPathComponent(
                "BAKDATA.R3-\(stamp).bak"
            )
            try originalSaveData.write(to: saveBackupURL, options: .atomic)
            try originalBaseData.write(to: baseBackupURL, options: .atomic)

            do {
                try baseData.data.write(to: baseDataURL, options: .atomic)
                try save.data.write(to: slot.url, options: .atomic)

                let verifiedSave = try SanguoSaveFile(
                    data: Data(contentsOf: slot.url)
                )
                let verifiedBase = try SanguoBaseData(
                    data: Data(contentsOf: baseDataURL)
                )
                guard verifiedSave.data == save.data,
                      verifiedBase.data == baseData.data
                else {
                    throw CocoaError(.fileWriteUnknown)
                }
            } catch {
                try? originalBaseData.write(
                    to: baseDataURL,
                    options: .atomic
                )
                try? originalSaveData.write(to: slot.url, options: .atomic)
                throw error
            }

            lastBackup = SanguoEditorBackup(
                slotID: selectedSlot,
                saveURL: saveBackupURL,
                baseDataURL: baseBackupURL
            )
            loadSelectedSlot(preservingNotice: true)
            notice = "已安全儲存，並建立附時間戳記的 MSAVE 與 BAKDATA 備份。"
        } catch {
            notice = "儲存失敗，已還原原有檔案：\(error.localizedDescription)"
        }
    }

    func restoreLastBackup(gameIsRunning: Bool) {
        guard !gameIsRunning else {
            notice = "請先結束 DOS 遊戲，再還原備份。"
            return
        }
        guard let gameURL,
              let backup = lastBackup,
              let slot = slots.first(where: { $0.id == backup.slotID })
        else {
            notice = "本次編輯工作階段尚無可還原的備份。"
            return
        }

        do {
            let saveData = try Data(contentsOf: backup.saveURL)
            let baseData = try Data(contentsOf: backup.baseDataURL)
            _ = try SanguoSaveFile(data: saveData)
            _ = try SanguoBaseData(data: baseData)
            try saveData.write(to: slot.url, options: .atomic)
            try baseData.write(
                to: gameURL.appendingPathComponent("BAKDATA.R3"),
                options: .atomic
            )
            selectedSlot = backup.slotID
            lastBackup = nil
            loadSelectedSlot(preservingNotice: true)
            notice = "已還原先前的存檔與基礎能力。"
        } catch {
            notice = "還原失敗：\(error.localizedDescription)"
        }
    }

    private func rosterCharacter(index: Int) -> SanguoRosterCharacter? {
        guard let saved = save?.character(index: index),
              let identity = baseData?.character(index: index)
        else {
            return nil
        }
        return SanguoRosterCharacter(
            id: index,
            name: identity.name,
            englishAlias: identity.englishAlias,
            factionCode: saved.factionCode,
            leaderMarker: saved.leaderMarker,
            classCode: saved.classCode,
            level: saved.level,
            experience: saved.experience,
            troopCount: saved.troopCount,
            maximumTroops: saved.maximumTroops,
            items: saved.items,
            attributes: identity.attributes
        )
    }

    private func loadSelectedSlot(preservingNotice: Bool = false) {
        guard let gameURL,
              let slot = slots.first(where: {
                  $0.id == selectedSlot && $0.isValid
              })
        else {
            save = nil
            baseData = nil
            selectedCharacterIndex = nil
            notice = "此存檔欄位沒有支援的 MSAVE 檔案。"
            return
        }

        do {
            save = try SanguoSaveFile(data: Data(contentsOf: slot.url))
            baseData = try SanguoBaseData(
                data: Data(
                    contentsOf: gameURL.appendingPathComponent("BAKDATA.R3")
                )
            )
            lastLoadedAt = Date()
            preserveCharacterSelection()
            if !preservingNotice {
                notice = "已從私人遊戲副本載入 \(slot.filename)。"
            }
        } catch {
            save = nil
            baseData = nil
            selectedCharacterIndex = nil
            notice = error.localizedDescription
        }
    }

    private func refreshSlotSummaries() {
        guard let gameURL else {
            slots = []
            return
        }
        let fileManager = FileManager.default
        slots = (0..<5).map { index in
            let url = gameURL.appendingPathComponent("MSAVE\(index).R3S")
            let attributes = try? fileManager.attributesOfItem(
                atPath: url.path
            )
            let modifiedAt = attributes?[.modificationDate] as? Date
            let valid = (try? SanguoSaveFile(
                data: Data(contentsOf: url)
            )) != nil
            return SanguoSaveSlotSummary(
                id: index,
                url: url,
                modifiedAt: modifiedAt,
                isValid: valid
            )
        }
    }

    private func preserveCharacterSelection() {
        let candidates = visibleCharacters
        let selectionIsVisible = selectedCharacterIndex.flatMap { index in
            candidates.contains { $0.id == index }
        } ?? false
        if !selectionIsVisible {
            selectedCharacterIndex = candidates.first?.id
        }
    }

    private static let backupTimestamp: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss-SSS"
        return formatter
    }()
}
