import AppKit
import SwiftUI

enum SanguoPalette {
    static let ink = Color(red: 0.075, green: 0.072, blue: 0.061)
    static let soot = Color(red: 0.145, green: 0.133, blue: 0.111)
    static let parchment = Color(red: 0.89, green: 0.83, blue: 0.70)
    static let paperLight = Color(red: 0.95, green: 0.91, blue: 0.81)
    static let lacquer = Color(red: 0.49, green: 0.105, blue: 0.085)
    static let jade = Color(red: 0.31, green: 0.43, blue: 0.36)
    static let bronze = Color(red: 0.61, green: 0.43, blue: 0.23)
    static let ash = Color(red: 0.47, green: 0.44, blue: 0.37)
}

@main
struct SanguoEiketsudenLauncherApp: App {
    @StateObject private var launcher = LauncherController()
    @StateObject private var saveEditor = SanguoSaveEditorController()
    @AppStorage("launchFullscreen") private var launchFullscreen = true

    var body: some Scene {
        WindowGroup("三國志英傑傳啟動器") {
            LauncherView(
                launcher: launcher,
                saveEditor: saveEditor,
                launchFullscreen: $launchFullscreen
            )
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultSize(width: 940, height: 590)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }

        Window("戰役攻略", id: CampaignGuide.windowID) {
            CampaignGuideView()
        }
        .defaultSize(width: 760, height: 780)
        .windowResizability(.contentMinSize)
    }
}

private struct LauncherView: View {
    private enum Workspace {
        case dispatch
        case roster
    }

    @ObservedObject var launcher: LauncherController
    @ObservedObject var saveEditor: SanguoSaveEditorController
    @Binding var launchFullscreen: Bool
    @State private var workspace: Workspace = .dispatch
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Group {
            switch workspace {
            case .dispatch:
                HStack(spacing: 0) {
                    campaignMap
                    dispatchPanel
                }
            case .roster:
                SanguoSaveEditorView(
                    editor: saveEditor,
                    gameIsRunning: launcher.phase == .running
                ) {
                    launcher.refreshCampaign()
                    workspace = .dispatch
                }
            }
        }
        .frame(width: 940, height: 590)
        .background(SanguoPalette.ink)
        .preferredColorScheme(.dark)
        .onAppear {
            launcher.prepareGameFiles()
            if let gameURL = launcher.gameURL {
                saveEditor.reload(gameURL: gameURL)
            }
        }
        .onChange(of: launcher.gameURL) { gameURL in
            if let gameURL {
                saveEditor.reload(gameURL: gameURL)
            }
        }
    }

    private var campaignMap: some View {
        Group {
            if let coverArtwork {
                coverPlate(coverArtwork)
            } else {
                fallbackCampaignMap
            }
        }
        .frame(width: 535)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(SanguoPalette.bronze.opacity(0.8))
                .frame(width: 1)
        }
    }

    private var coverArtwork: NSImage? {
        guard let url = Bundle.main.url(
            forResource: "cover",
            withExtension: "jpg"
        ) else {
            return nil
        }
        return NSImage(contentsOf: url)
    }

    private func coverPlate(_ artwork: NSImage) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text("本傳封面")
                Spacer()
                Text("一九九五年典藏")
            }
            .font(.system(size: 8, weight: .bold, design: .monospaced))
            .tracking(1)
            .foregroundStyle(SanguoPalette.parchment.opacity(0.58))
            .padding(.horizontal, 22)
            .frame(height: 42)

            Image(nsImage: artwork)
                .resizable()
                .interpolation(.none)
                .scaledToFit()
                .frame(width: 535, height: 334)
                .background(Color.black)
                .overlay {
                    Rectangle()
                        .stroke(SanguoPalette.bronze.opacity(0.55), lineWidth: 1)
                }

            VStack(alignment: .leading, spacing: 0) {
                Text("三國志英傑傳")
                    .font(.custom("STSong", size: 31).weight(.bold))
                    .foregroundStyle(SanguoPalette.paperLight)

                Text("光榮・英傑傳系列")
                    .font(.custom("STSong", size: 11).weight(.semibold))
                    .tracking(1.8)
                    .foregroundStyle(SanguoPalette.bronze)
                    .padding(.top, 5)

                Rectangle()
                    .fill(SanguoPalette.ash.opacity(0.38))
                    .frame(height: 1)
                    .padding(.vertical, 17)

                HStack {
                    Text("DOS / V · 繁體中文版")
                    Spacer()
                    Text("本機典藏")
                }
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .tracking(0.7)
                .foregroundStyle(SanguoPalette.parchment.opacity(0.44))
            }
            .padding(.horizontal, 27)
            .padding(.top, 21)
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .background(SanguoPalette.ink)
    }

    private var fallbackCampaignMap: some View {
        ZStack {
            SanguoPalette.parchment
            MapPaperTexture()
                .opacity(0.30)
            RiverShape()
                .stroke(
                    SanguoPalette.jade.opacity(0.72),
                    style: StrokeStyle(lineWidth: 22, lineCap: .round)
                )
                .padding(42)
            RiverShape()
                .stroke(
                    SanguoPalette.paperLight.opacity(0.50),
                    style: StrokeStyle(lineWidth: 2, dash: [5, 7])
                )
                .padding(42)
            CampaignRoute()
                .stroke(
                    SanguoPalette.lacquer.opacity(0.68),
                    style: StrokeStyle(lineWidth: 2, dash: [8, 6])
                )
                .padding(54)
            CampaignMarkers()
            mapTitle
        }
    }

    private var mapTitle: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("DOS / V · 繁體中文版")
                Spacer()
                Text("一九九五年典藏")
            }
            .font(.system(size: 9, weight: .bold, design: .monospaced))
            .tracking(1.1)
            .foregroundStyle(SanguoPalette.ink.opacity(0.52))

            Spacer()

            Text("三國志英傑傳")
                .font(
                    .custom("STSong", size: 39)
                    .weight(.bold)
                )
                .foregroundStyle(SanguoPalette.ink)

            Text("光榮・英傑傳系列")
                .font(.custom("STSong", size: 12).weight(.semibold))
                .tracking(2.2)
                .foregroundStyle(SanguoPalette.lacquer)
                .padding(.top, 6)

            HStack(spacing: 10) {
                Rectangle()
                    .fill(SanguoPalette.lacquer)
                    .frame(width: 52, height: 2)
                Text("原汁原味保存的經典戰役")
                    .font(.custom("STSong", size: 11).weight(.medium))
                    .foregroundStyle(SanguoPalette.ink.opacity(0.65))
            }
            .padding(.top, 19)
        }
        .padding(27)
    }

    private var dispatchPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("戰役出發")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .tracking(1.5)
                        .foregroundStyle(SanguoPalette.bronze)
                    Text("征途在前。")
                        .font(.custom("STSong", size: 29).weight(.semibold))
                        .foregroundStyle(SanguoPalette.paperLight)
                }
                Spacer()
                SealMark()
            }

            dispatch
                .padding(.top, 31)

            status
                .padding(.top, 26)

            Button {
                launcher.launch(fullscreen: launchFullscreen)
            } label: {
                HStack {
                    Text(
                        launcher.phase == .running
                            ? "戰役進行中"
                            : "進入戰役"
                    )
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 13, weight: .semibold))
                }
            }
            .buttonStyle(CampaignButtonStyle())
            .disabled(!launcher.canLaunch)
            .accessibilityIdentifier("enterCampaign")
            .padding(.top, 24)

            HStack(spacing: 14) {
                Toggle("啟動時全螢幕", isOn: $launchFullscreen)
                    .toggleStyle(.checkbox)
                    .foregroundStyle(SanguoPalette.parchment.opacity(0.82))

                Spacer()

                if launcher.needsDOSBox {
                    Button("取得 DOSBox Staging") {
                        launcher.openDOSBoxWebsite()
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(SanguoPalette.bronze)
                } else {
                    HStack(spacing: 14) {
                        Button("戰役攻略") {
                            openWindow(id: CampaignGuide.windowID)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(SanguoPalette.bronze)

                        Button("武將名冊") {
                            if let gameURL = launcher.gameURL {
                                saveEditor.reload(gameURL: gameURL)
                            }
                            workspace = .roster
                        }
                        .buttonStyle(.plain)
                        .disabled(launcher.gameURL == nil)
                        .foregroundStyle(SanguoPalette.bronze)

                        Button("私人遊戲檔案") {
                            launcher.revealGameFiles()
                        }
                        .buttonStyle(.plain)
                        .disabled(launcher.gameURL == nil)
                        .foregroundStyle(SanguoPalette.parchment.opacity(0.82))
                    }
                }
            }
            .font(.system(size: 11, weight: .medium))
            .padding(.top, 16)

            Spacer()

            VStack(spacing: 10) {
                HStack {
                    Text("啟動設定")
                    Spacer()
                    Text("\(GameInstallation.launchCycles.formatted()) 循環")
                        .foregroundStyle(SanguoPalette.parchment)
                }
                Rectangle()
                    .fill(SanguoPalette.ash.opacity(0.38))
                    .frame(height: 1)
                HStack {
                    Text("遊戲本體")
                    Spacer()
                    Text("保持原樣 · 存檔分開保存")
                }
            }
            .font(.system(size: 8, weight: .bold, design: .monospaced))
            .tracking(0.75)
            .foregroundStyle(SanguoPalette.parchment.opacity(0.42))
        }
        .padding(.top, 31)
        .padding(.horizontal, 32)
        .padding(.bottom, 27)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SanguoPalette.ink)
    }

    @ViewBuilder
    private var dispatch: some View {
        if let campaign = launcher.campaign {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("存檔 \(campaign.slot + 1)")
                    Spacer()
                    Text("共 \(campaign.availableSlots.count) 個存檔")
                }
                .font(.system(size: 8, weight: .bold, design: .monospaced))
                .tracking(1)
                .foregroundStyle(SanguoPalette.lacquer)

                Text(campaign.chapterTitle)
                    .font(.custom("STSong", size: 18).weight(.semibold))
                    .foregroundStyle(SanguoPalette.ink)

                if let description = campaign.battleDescription {
                    Text(description)
                        .font(.custom("STSong", size: 13))
                        .foregroundStyle(SanguoPalette.soot.opacity(0.72))
                        .lineLimit(2)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .background(SanguoPalette.paperLight)
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(SanguoPalette.lacquer)
                    .frame(width: 3)
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text("尚無戰役存檔")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .tracking(1)
                    .foregroundStyle(SanguoPalette.lacquer)
                Text("進入遊戲並儲存後，這裡會顯示最新戰況。")
                    .font(.custom("STSong", size: 13).weight(.medium))
                    .foregroundStyle(SanguoPalette.ink)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(SanguoPalette.paperLight)
        }
    }

    private var status: some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(statusColour)
                .frame(width: 8, height: 8)
                .padding(.top, 5)
            VStack(alignment: .leading, spacing: 5) {
                Text(launcher.statusTitle)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(SanguoPalette.paperLight)
                Text(launcher.statusDetail)
                    .font(.system(size: 12))
                    .foregroundStyle(SanguoPalette.parchment.opacity(0.62))
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(minHeight: 63, alignment: .top)
    }

    private var statusColour: Color {
        switch launcher.phase {
        case .ready, .stopped:
            return SanguoPalette.jade
        case .preparing:
            return SanguoPalette.bronze
        case .running:
            return SanguoPalette.lacquer
        case .failed:
            return .red
        }
    }
}

struct MapPaperTexture: View {
    var body: some View {
        Canvas { context, size in
            let spacing: CGFloat = 22
            var x: CGFloat = 0
            while x <= size.width {
                var y: CGFloat = 0
                while y <= size.height {
                    let rect = CGRect(x: x, y: y, width: 1.1, height: 1.1)
                    context.fill(
                        Path(ellipseIn: rect),
                        with: .color(SanguoPalette.ink.opacity(0.22))
                    )
                    y += spacing
                }
                x += spacing
            }
        }
    }
}

private struct RiverShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + 20, y: rect.minY + 70))
        path.addCurve(
            to: CGPoint(x: rect.maxX - 10, y: rect.maxY - 70),
            control1: CGPoint(x: rect.maxX * 0.76, y: rect.minY + 120),
            control2: CGPoint(x: rect.minX + 60, y: rect.maxY * 0.66)
        )
        return path
    }
}

private struct CampaignRoute: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + 42, y: rect.maxY - 62))
        path.addCurve(
            to: CGPoint(x: rect.maxX - 35, y: rect.minY + 58),
            control1: CGPoint(x: rect.width * 0.40, y: rect.height * 0.68),
            control2: CGPoint(x: rect.width * 0.55, y: rect.height * 0.22)
        )
        return path
    }
}

private struct CampaignMarkers: View {
    var body: some View {
        GeometryReader { proxy in
            marker("涿郡", x: 0.24, y: 0.72, in: proxy.size)
            marker("汜水關", x: 0.47, y: 0.54, in: proxy.size, emphasis: true)
            marker("虎牢關", x: 0.66, y: 0.39, in: proxy.size)
            marker("洛陽", x: 0.79, y: 0.27, in: proxy.size)
        }
    }

    private func marker(
        _ label: String,
        x: CGFloat,
        y: CGFloat,
        in size: CGSize,
        emphasis: Bool = false
    ) -> some View {
        VStack(spacing: 5) {
            ZStack {
                Circle()
                    .fill(
                        emphasis
                            ? SanguoPalette.lacquer
                            : SanguoPalette.ink
                    )
                    .frame(width: emphasis ? 13 : 9, height: emphasis ? 13 : 9)
                Circle()
                    .stroke(SanguoPalette.paperLight, lineWidth: 1)
                    .frame(width: emphasis ? 5 : 3, height: emphasis ? 5 : 3)
            }
            Text(label)
                .font(.custom("STSong", size: 11).weight(.semibold))
                .foregroundStyle(SanguoPalette.ink.opacity(0.72))
        }
        .position(x: size.width * x, y: size.height * y)
    }
}

private struct SealMark: View {
    var body: some View {
        Text("英\n傑")
            .font(.custom("STSong", size: 13).weight(.bold))
            .multilineTextAlignment(.center)
            .lineSpacing(-3)
            .foregroundStyle(SanguoPalette.lacquer)
            .frame(width: 38, height: 38)
            .overlay {
                Rectangle()
                    .stroke(SanguoPalette.lacquer, lineWidth: 2)
                    .padding(2)
            }
            .rotationEffect(.degrees(-2))
    }
}

private struct CampaignButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .bold, design: .monospaced))
            .tracking(1.15)
            .foregroundStyle(SanguoPalette.paperLight.opacity(isEnabled ? 1 : 0.55))
            .padding(.horizontal, 17)
            .frame(height: 48)
            .background(
                isEnabled
                    ? configuration.isPressed
                        ? SanguoPalette.bronze
                        : SanguoPalette.lacquer
                    : SanguoPalette.lacquer.opacity(0.38)
            )
            .contentShape(Rectangle())
    }
}
