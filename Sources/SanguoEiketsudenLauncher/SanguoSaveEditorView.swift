import SwiftUI

struct SanguoSaveEditorView: View {
    private enum DetailSection {
        case unit
        case items
    }

    @ObservedObject var editor: SanguoSaveEditorController
    let gameIsRunning: Bool
    let onClose: () -> Void
    @State private var detailSection: DetailSection = .unit

    var body: some View {
        VStack(spacing: 0) {
            editorHeader
            HStack(spacing: 0) {
                rosterPane
                detailPane
            }
        }
        .frame(width: 940, height: 590)
        .background(SanguoPalette.ink)
        .preferredColorScheme(.dark)
    }

    private var editorHeader: some View {
        HStack(spacing: 17) {
            Button(action: onClose) {
                HStack(spacing: 7) {
                    Image(systemName: "arrow.left")
                    Text("返回出發")
                }
            }
            .buttonStyle(.plain)
            .font(.system(size: 9, weight: .bold, design: .monospaced))
            .tracking(1)
            .foregroundStyle(SanguoPalette.parchment.opacity(0.72))

            Rectangle()
                .fill(SanguoPalette.ash.opacity(0.38))
                .frame(width: 1, height: 22)

            VStack(alignment: .leading, spacing: 3) {
                Text("武將名冊")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .tracking(1.4)
                    .foregroundStyle(SanguoPalette.bronze)
                Text("武將、兵種與道具編輯器")
                    .font(.custom("STSong", size: 17).weight(.semibold))
                    .foregroundStyle(SanguoPalette.paperLight)
            }

            Spacer()

            Text("存檔欄位")
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .tracking(1)
                .foregroundStyle(SanguoPalette.parchment.opacity(0.42))

            HStack(spacing: 5) {
                ForEach(editor.slots) { slot in
                    Button {
                        editor.chooseSlot(slot.id)
                    } label: {
                        Text("\(slot.id + 1)")
                            .frame(width: 25, height: 25)
                            .background(
                                editor.selectedSlot == slot.id
                                    ? SanguoPalette.lacquer
                                    : SanguoPalette.soot
                            )
                            .overlay {
                                Rectangle()
                                    .stroke(
                                        slot.isValid
                                            ? SanguoPalette.bronze.opacity(0.65)
                                            : SanguoPalette.ash.opacity(0.22),
                                        lineWidth: 1
                                    )
                            }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(
                        slot.isValid
                            ? SanguoPalette.paperLight
                            : SanguoPalette.ash.opacity(0.45)
                    )
                    .disabled(!slot.isValid)
                }
            }

            Button {
                editor.refreshFromDisk()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .frame(width: 27, height: 27)
            }
            .buttonStyle(.plain)
            .foregroundStyle(SanguoPalette.parchment.opacity(0.78))
            .help("從磁碟重新載入")
        }
        .padding(.horizontal, 20)
        .frame(height: 62)
        .background(SanguoPalette.ink)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(SanguoPalette.bronze.opacity(0.55))
                .frame(height: 1)
        }
    }

    private var rosterPane: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(SanguoPalette.ash)
                    TextField(
                        "",
                        text: $editor.searchText,
                        prompt: Text("搜尋姓名、兵種或編號")
                            .foregroundColor(SanguoPalette.ash)
                    )
                        .textFieldStyle(.plain)
                        .font(.system(size: 11))
                        .foregroundStyle(SanguoPalette.ink)
                }
                .padding(.horizontal, 10)
                .frame(height: 32)
                .background(SanguoPalette.paperLight)
                .overlay {
                    Rectangle()
                        .stroke(SanguoPalette.ink.opacity(0.15), lineWidth: 1)
                }

                HStack(spacing: 0) {
                    scopeButton(
                        "劉備軍",
                        selected: editor.alliedOnly
                    ) {
                        editor.alliedOnly = true
                        selectFirstVisibleIfNeeded()
                    }
                    scopeButton(
                        "全部 384",
                        selected: !editor.alliedOnly
                    ) {
                        editor.alliedOnly = false
                        selectFirstVisibleIfNeeded()
                    }
                }

                Toggle("只顯示待套用", isOn: $editor.changedOnly)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(SanguoPalette.ink.opacity(0.68))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)

            Rectangle()
                .fill(SanguoPalette.ink.opacity(0.16))
                .frame(height: 1)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(editor.visibleCharacters) { character in
                        rosterRow(character)
                    }

                    if editor.visibleCharacters.isEmpty {
                        Text("找不到符合條件的武將。")
                            .font(.custom("STSong", size: 11))
                            .foregroundStyle(SanguoPalette.ash)
                            .padding(.top, 30)
                    }
                }
            }
        }
        .frame(width: 292)
        .background(SanguoPalette.parchment)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(SanguoPalette.bronze.opacity(0.7))
                .frame(width: 1)
        }
    }

    private func scopeButton(
        _ label: String,
        selected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(label)
                .frame(maxWidth: .infinity)
                .frame(height: 26)
                .background(
                    selected
                        ? SanguoPalette.lacquer
                        : SanguoPalette.paperLight
                )
                .foregroundStyle(
                    selected
                        ? SanguoPalette.paperLight
                        : SanguoPalette.ink.opacity(0.58)
                )
        }
        .buttonStyle(.plain)
        .font(.system(size: 8, weight: .bold, design: .monospaced))
        .tracking(0.7)
        .overlay {
            Rectangle()
                .stroke(SanguoPalette.ink.opacity(0.15), lineWidth: 1)
        }
    }

    private func rosterRow(_ character: SanguoRosterCharacter) -> some View {
        Button {
            editor.selectCharacter(character.id)
        } label: {
            HStack(spacing: 10) {
                Text(String(format: "%03X", character.id))
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .foregroundStyle(
                        editor.selectedCharacterIndex == character.id
                            ? SanguoPalette.paperLight.opacity(0.65)
                            : SanguoPalette.lacquer
                    )
                    .frame(width: 25, alignment: .leading)

                VStack(alignment: .leading, spacing: 3) {
                    Text(character.name)
                        .font(.custom("STSong", size: 13).weight(.semibold))
                    Text(rosterMetadata(character))
                        .font(.system(size: 8, weight: .medium, design: .monospaced))
                        .opacity(0.62)
                }
                Spacer()
                Text("級\(character.level)")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
            }
            .padding(.horizontal, 13)
            .frame(height: 48)
            .foregroundStyle(
                editor.selectedCharacterIndex == character.id
                    ? SanguoPalette.paperLight
                    : SanguoPalette.ink
            )
            .background(
                editor.selectedCharacterIndex == character.id
                    ? SanguoPalette.lacquer
                    : Color.clear
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(SanguoPalette.ink.opacity(0.10))
                .frame(height: 1)
        }
    }

    private var detailPane: some View {
        ZStack {
            SanguoPalette.ink
            if let character = editor.selectedCharacter {
                characterDetail(character)
            } else {
                VStack(spacing: 8) {
                    Text("未選擇武將")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(1.4)
                        .foregroundStyle(SanguoPalette.bronze)
                    Text(editor.notice)
                        .font(.system(size: 13, design: .serif))
                        .foregroundStyle(SanguoPalette.parchment.opacity(0.6))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func characterDetail(
        _ character: SanguoRosterCharacter
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(character.name)
                        .font(.custom("STSong", size: 28).weight(.bold))
                        .foregroundStyle(SanguoPalette.paperLight)
                    Text(
                        "\(character.factionLabel) · 武將編號 \(String(format: "%03X", character.id))"
                    )
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(SanguoPalette.parchment.opacity(0.48))
                }
                Spacer()
                SealMarkEditor()
            }
            .padding(.bottom, 19)

            Rectangle()
                .fill(SanguoPalette.ash.opacity(0.34))
                .frame(height: 1)

            detailSectionPicker
                .padding(.top, 14)

            Group {
                switch detailSection {
                case .unit:
                    unitRecord(character)
                case .items:
                    itemRecord(character)
                }
            }
            .padding(.top, 15)

            Spacer()

            noticeStrip
            actionStrip
        }
        .padding(.top, 24)
        .padding(.horizontal, 27)
        .padding(.bottom, 20)
    }

    private var detailSectionPicker: some View {
        HStack(spacing: 0) {
            detailSectionButton(
                "武將與兵種",
                selected: detailSection == .unit
            ) {
                detailSection = .unit
            }
            detailSectionButton(
                "攜帶道具",
                selected: detailSection == .items
            ) {
                detailSection = .items
            }
            Spacer()
        }
    }

    private func detailSectionButton(
        _ label: String,
        selected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(label)
                .frame(height: 26)
                .padding(.horizontal, 12)
                .foregroundStyle(
                    selected
                        ? SanguoPalette.paperLight
                        : SanguoPalette.parchment.opacity(0.42)
                )
                .background(
                    selected
                        ? SanguoPalette.lacquer
                        : Color.clear
                )
        }
        .buttonStyle(.plain)
        .font(.system(size: 8, weight: .bold, design: .monospaced))
        .tracking(0.8)
        .overlay {
            Rectangle()
                .stroke(SanguoPalette.ash.opacity(0.32), lineWidth: 1)
        }
    }

    private func unitRecord(
        _ character: SanguoRosterCharacter
    ) -> some View {
        HStack(alignment: .top, spacing: 28) {
            VStack(alignment: .leading, spacing: 14) {
                sectionLabel("本存檔資料")

                VStack(spacing: 0) {
                    classRow(character)
                    valueDivider
                    stepperRow(
                        "等級",
                        value: character.level,
                        range: 1...99
                    ) { newValue in
                        editor.updateLevel(newValue)
                    }
                    valueDivider
                    stepperRow(
                        "經驗",
                        value: character.experience,
                        range: 0...99
                    ) { newValue in
                        editor.updateExperience(newValue)
                    }
                    valueDivider
                    HStack {
                        Text("兵力")
                        Spacer()
                        Text("\(character.troopCount.formatted()) / \(character.maximumTroops.formatted())")
                            .foregroundStyle(SanguoPalette.paperLight)
                    }
                    .frame(height: 38)
                }
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .tracking(0.65)
                .foregroundStyle(SanguoPalette.parchment.opacity(0.52))

                Text("變更等級或兵種時，兵力會恢復為重新計算後的上限。")
                    .font(.custom("STSong", size: 10))
                    .foregroundStyle(SanguoPalette.parchment.opacity(0.43))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Rectangle()
                .fill(SanguoPalette.ash.opacity(0.28))
                .frame(width: 1, height: 236)

            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    sectionLabel("基礎能力")
                    Spacer()
                    Text("所有存檔共用")
                        .font(.system(size: 7, weight: .bold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(SanguoPalette.lacquer)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(SanguoPalette.parchment)
                }

                VStack(spacing: 0) {
                    attributeStepper(
                        "統率",
                        value: character.attributes.leadership
                    ) { delta in
                        editor.updateAttributes {
                            $0.leadership += delta
                        }
                    }
                    valueDivider
                    attributeStepper(
                        "武力",
                        value: character.attributes.strength
                    ) { delta in
                        editor.updateAttributes {
                            $0.strength += delta
                        }
                    }
                    valueDivider
                    attributeStepper(
                        "智力",
                        value: character.attributes.intelligence
                    ) { delta in
                        editor.updateAttributes {
                            $0.intelligence += delta
                        }
                    }
                }

                Text("這三項數值儲存在 BAKDATA.R3；變更後會影響此武將在所有存檔中的資料。")
                    .font(.custom("STSong", size: 10))
                    .foregroundStyle(SanguoPalette.parchment.opacity(0.43))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func itemRecord(
        _ character: SanguoRosterCharacter
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionLabel("八格攜帶道具")
                Spacer()
                Text(
                    "已用 \(character.items.filter { $0 != SanguoSaveFile.emptyItemCode }.count) / \(SanguoSaveFile.itemSlotCount)"
                )
                .font(.system(size: 7, weight: .bold, design: .monospaced))
                .tracking(0.8)
                .foregroundStyle(SanguoPalette.bronze)
            }

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 8),
                    GridItem(.flexible(), spacing: 8),
                ],
                spacing: 7
            ) {
                ForEach(0..<SanguoSaveFile.itemSlotCount, id: \.self) {
                    slot in
                    itemSlotRow(character, slot: slot)
                }
            }

            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "lock.shield")
                    .foregroundStyle(SanguoPalette.jade)
                Text(
                    "只會變更此武將已驗證的八個存檔位元組。FF 代表空格；63 項名稱均取自此版本的 BAKDATA.R3。"
                )
                .fixedSize(horizontal: false, vertical: true)
            }
            .font(.system(size: 10))
            .foregroundStyle(SanguoPalette.parchment.opacity(0.46))
        }
    }

    private func itemSlotRow(
        _ character: SanguoRosterCharacter,
        slot: Int
    ) -> some View {
        HStack(spacing: 9) {
            Text(String(format: "%02d", slot + 1))
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .foregroundStyle(SanguoPalette.lacquer)

            Picker(
                "",
                selection: Binding(
                    get: { character.items[slot] },
                    set: { newCode in
                        editor.updateItem(
                            newCode == SanguoSaveFile.emptyItemCode
                                ? nil
                                : newCode,
                            slot: slot
                        )
                    }
                )
            ) {
                Text("FF · （空）")
                    .tag(SanguoSaveFile.emptyItemCode)
                ForEach(editor.availableItems) { item in
                    Text(
                        "\(item.codeLabel) · \(item.traditionalName) · \(item.categoryName)"
                    )
                    .tag(item.id)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(maxWidth: .infinity, alignment: .leading)
            .tint(SanguoPalette.paperLight)
        }
        .padding(.horizontal, 10)
        .frame(height: 36)
        .background(SanguoPalette.soot)
        .overlay {
            Rectangle()
                .stroke(SanguoPalette.ash.opacity(0.30), lineWidth: 1)
        }
    }

    private func classRow(_ character: SanguoRosterCharacter) -> some View {
        HStack {
            Text("兵種")
            Spacer()
            Picker(
                "",
                selection: Binding(
                    get: { character.classCode },
                    set: { newValue in
                        editor.updateClass(newValue)
                    }
                )
            ) {
                ForEach(editor.availableClassesForSelection) { unitClass in
                    Text(
                        "\(unitClass.codeLabel) · \(unitClass.traditionalName)"
                    )
                    .tag(unitClass.id)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(maxWidth: 220, alignment: .trailing)
            .tint(SanguoPalette.paperLight)
        }
        .frame(height: 38)
    }

    private func stepperRow(
        _ label: String,
        value: Int,
        range: ClosedRange<Int>,
        setter: @escaping (Int) -> Void
    ) -> some View {
        HStack {
            Text(label)
            Spacer()
            Button {
                setter(max(range.lowerBound, value - 1))
            } label: {
                Image(systemName: "minus")
            }
            .disabled(value <= range.lowerBound)
            Text("\(value)")
                .foregroundStyle(SanguoPalette.paperLight)
                .frame(width: 28)
            Button {
                setter(min(range.upperBound, value + 1))
            } label: {
                Image(systemName: "plus")
            }
            .disabled(value >= range.upperBound)
        }
        .buttonStyle(.plain)
        .frame(height: 38)
    }

    private func attributeStepper(
        _ label: String,
        value: Int,
        adjust: @escaping (Int) -> Void
    ) -> some View {
        HStack {
            Text(label)
            Spacer()
            Button {
                adjust(-1)
            } label: {
                Image(systemName: "minus")
            }
            .disabled(value <= 0)
            Text("\(value)")
                .foregroundStyle(SanguoPalette.paperLight)
                .frame(width: 28)
            Button {
                adjust(1)
            } label: {
                Image(systemName: "plus")
            }
            .disabled(value >= 100)
        }
        .buttonStyle(.plain)
        .frame(height: 38)
        .font(.system(size: 9, weight: .bold, design: .monospaced))
        .tracking(0.65)
        .foregroundStyle(SanguoPalette.parchment.opacity(0.52))
    }

    private var valueDivider: some View {
        Rectangle()
            .fill(SanguoPalette.ash.opacity(0.22))
            .frame(height: 1)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 8, weight: .bold, design: .monospaced))
            .tracking(1.2)
            .foregroundStyle(SanguoPalette.bronze)
    }

    private var noticeStrip: some View {
        HStack(spacing: 9) {
            Circle()
                .fill(
                    editor.pendingByteCount > 0
                        ? SanguoPalette.lacquer
                        : SanguoPalette.jade
                )
                .frame(width: 7, height: 7)
            Text(editor.notice)
                .lineLimit(2)
            Spacer()
            Text("待套用 \(editor.pendingByteCount) 位元組")
                .font(.system(size: 7, weight: .bold, design: .monospaced))
                .tracking(0.8)
                .foregroundStyle(SanguoPalette.bronze)
        }
        .font(.system(size: 10))
        .foregroundStyle(SanguoPalette.parchment.opacity(0.58))
        .padding(.vertical, 12)
    }

    private var actionStrip: some View {
        HStack(spacing: 12) {
            Button("放棄待套用變更") {
                editor.revertChanges()
            }
            .buttonStyle(EditorSecondaryButtonStyle())
            .disabled(editor.pendingByteCount == 0)

            if editor.lastBackup != nil {
                Button("還原上次備份") {
                    editor.restoreLastBackup(gameIsRunning: gameIsRunning)
                }
                .buttonStyle(.plain)
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .tracking(0.7)
                .foregroundStyle(SanguoPalette.bronze)
            }

            Spacer()

            Button("套用並備份") {
                editor.applyChanges(gameIsRunning: gameIsRunning)
            }
            .buttonStyle(EditorPrimaryButtonStyle())
            .disabled(editor.pendingByteCount == 0 || gameIsRunning)
        }
    }

    private func rosterMetadata(
        _ character: SanguoRosterCharacter
    ) -> String {
        let name = SanguoClassCatalogue
            .unitClass(code: character.classCode)?.englishName
            ?? "未知兵種"
        let traditionalName = SanguoClassCatalogue
            .unitClass(code: character.classCode)?.traditionalName
            ?? name
        return "\(traditionalName) · \(character.factionLabel)"
    }

    private func selectFirstVisibleIfNeeded() {
        if let selected = editor.selectedCharacterIndex,
           editor.visibleCharacters.contains(where: { $0.id == selected })
        {
            return
        }
        editor.selectCharacter(editor.visibleCharacters.first?.id ?? 0)
    }
}

private struct SealMarkEditor: View {
    var body: some View {
        Text("將\n錄")
            .font(.custom("STSong", size: 12).weight(.bold))
            .multilineTextAlignment(.center)
            .lineSpacing(-3)
            .foregroundStyle(SanguoPalette.lacquer)
            .frame(width: 35, height: 35)
            .overlay {
                Rectangle()
                    .stroke(SanguoPalette.lacquer, lineWidth: 2)
                    .padding(2)
            }
            .rotationEffect(.degrees(-2))
    }
}

private struct EditorPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 9, weight: .bold, design: .monospaced))
            .tracking(1)
            .foregroundStyle(SanguoPalette.paperLight.opacity(isEnabled ? 1 : 0.45))
            .padding(.horizontal, 17)
            .frame(height: 38)
            .background(
                isEnabled
                    ? configuration.isPressed
                        ? SanguoPalette.bronze
                        : SanguoPalette.lacquer
                    : SanguoPalette.lacquer.opacity(0.25)
            )
    }
}

private struct EditorSecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 8, weight: .bold, design: .monospaced))
            .tracking(0.8)
            .foregroundStyle(SanguoPalette.parchment.opacity(isEnabled ? 0.78 : 0.3))
            .padding(.horizontal, 13)
            .frame(height: 36)
            .overlay {
                Rectangle()
                    .stroke(SanguoPalette.ash.opacity(isEnabled ? 0.55 : 0.2))
            }
    }
}
