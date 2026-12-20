import XCTest

final class LaunchTests: XCTestCase {
    func testLaunchShowsTabsAndLocalLocation() {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(tab(app, zh: "文件", en: "Files").waitForExistence(timeout: 8))
        XCTAssertTrue(tab(app, zh: "媒体库", en: "Library").exists)
        XCTAssertTrue(tab(app, zh: "设置", en: "Settings").exists)
        openFiles(app)
        XCTAssertTrue(text(app, zh: "本机文档", en: "On My Device").waitForExistence(timeout: 5))
    }

    func testOpenLocalDocumentsAndSettings() {
        let app = XCUIApplication()
        app.launch()
        openFiles(app)

        let local = text(app, zh: "本机文档", en: "On My Device")
        XCTAssertTrue(local.waitForExistence(timeout: 8))
        local.tap()
        XCTAssertTrue(app.navigationBars.element.waitForExistence(timeout: 5))

        tab(app, zh: "设置", en: "Settings").tap()
        XCTAssertTrue(text(app, zh: "显示隐藏文件", en: "Show Hidden Files").waitForExistence(timeout: 5))
        XCTAssertTrue(button(app, zh: "清除播放历史", en: "Clear Playback History").waitForExistence(timeout: 5))
    }

    func testPreviewTextAndPlaySeededVideo() {
        let app = XCUIApplication()
        app.launchArguments.append("-UITestSeedDocuments")
        app.launch()
        openFiles(app)

        let local = text(app, zh: "本机文档", en: "On My Device")
        XCTAssertTrue(local.waitForExistence(timeout: 8))
        local.tap()

        let readme = text(app, zh: "uitest-readme.txt", en: "uitest-readme.txt")
        XCTAssertTrue(readme.waitForExistence(timeout: 8))
        readme.tap()
        XCTAssertTrue(button(app, zh: "关闭", en: "Close").waitForExistence(timeout: 8))
        button(app, zh: "关闭", en: "Close").tap()

        let clip = text(app, zh: "uitest-clip.mp4", en: "uitest-clip.mp4")
        XCTAssertTrue(clip.waitForExistence(timeout: 8))
        clip.tap()
        XCTAssertTrue(button(app, zh: "关闭", en: "Close").waitForExistence(timeout: 8))
        button(app, zh: "关闭", en: "Close").tap()
    }

    private func openFiles(_ app: XCUIApplication) {
        let files = tab(app, zh: "文件", en: "Files")
        XCTAssertTrue(files.waitForExistence(timeout: 8))
        files.tap()
    }

    private func tab(_ app: XCUIApplication, zh: String, en: String) -> XCUIElement {
        let chinese = app.tabBars.buttons[zh]
        if chinese.waitForExistence(timeout: 2) { return chinese }
        return app.tabBars.buttons[en]
    }

    private func text(_ app: XCUIApplication, zh: String, en: String) -> XCUIElement {
        let chinese = app.staticTexts[zh]
        if chinese.waitForExistence(timeout: 2) { return chinese }
        return app.staticTexts[en]
    }

    private func button(_ app: XCUIApplication, zh: String, en: String) -> XCUIElement {
        let chinese = app.buttons[zh]
        if chinese.waitForExistence(timeout: 2) { return chinese }
        return app.buttons[en]
    }
}
