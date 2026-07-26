import Foundation
import Testing
@testable import SanguoEiketsudenLauncher

struct CampaignGuideTests {
    @Test
    func parsesTheBundledOfflineFieldManual() throws {
        let markdown = try CampaignGuide.loadMarkdown()
        let document = try CampaignGuideDocument.parse(markdown)

        #expect(document.title == "《三國志英傑傳》戰役攻略手冊")
        #expect(document.chapters.count == 8)
        #expect(document.entries.count >= 50)
        #expect(document.entries.contains { $0.title.contains("長坂坡之戰 II") })
        #expect(document.entries.contains { $0.title.contains("鄴城之戰 III") })
    }

    @Test
    func searchIncludesChapterTitleAndEntryContents() throws {
        let document = try CampaignGuideDocument.parse(
            """
            # 攻略手冊
            ## 最終章
            ### 鄴城

            **要點：** 玉璽及趙雲
            """
        )
        let entry = try #require(document.entries.first)

        #expect(entry.matches("最終"))
        #expect(entry.matches("玉璽"))
        #expect(entry.matches("趙雲"))
    }

    @Test
    @MainActor
    func zeroResultSearchDoesNotLeaveAStaleEntryVisible() {
        let controller = CampaignGuideController(
            markdown: """
                # 攻略手冊
                ## 序章
                ### 汜水關

                **目標：** 擊破華雄
                """
        )

        #expect(controller.selectedEntry != nil)
        controller.searchText = "不存在的戰場"
        #expect(controller.visibleEntryCount == 0)
        #expect(controller.selectedEntry == nil)
    }

    @Test
    func retainsTheAttributedSecureSource() {
        #expect(CampaignGuide.sourceURL.scheme == "https")
        #expect(CampaignGuide.sourceURL.host == "games.sina.com.cn")
        #expect(
            CampaignGuide.sourceURL.path
                == "/t/h/2005-03-01/1895.shtml"
        )
        #expect(CampaignGuide.sourceName == "新浪遊戲")
    }
}
