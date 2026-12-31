import XCTest

/// 앱이 켜지는지만 본다. 꼼꼼한 검사는 분리된 QA 세션이 QA/ 아래에 쓴다.
final class LaunchSmokeTests: XCTestCase {
    func testAppLaunches() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
    }

    /// 카메라를 허용한 사람이 다시 켤 때 하얀 화면에서 멈추지 않고 바로 누를 수 있다.
    func testCameraScreenAnswersRightAfterLaunch() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR", "-hasSeenOnboarding", "YES"]
        app.launch()
        allowWhatItAsks()
        for _ in 0..<2 {
            app.terminate()
            app.launch()
            let browse = app.buttons["모아보기"].firstMatch
            XCTAssertTrue(browse.waitForExistence(timeout: 10), "카메라 화면이 안 나온다")
            browse.tap()
            XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 5), "모아보기를 눌렀는데 열리지 않는다")
        }
    }

    /// 영어로 켜면 처음 만들어 주는 수집함 이름도 영어다. (한국어 이름이 남아 있던 기기는 켤 때 바뀐다)
    func testFirstBookIsNamedInEnglish() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en-US)", "-AppleLocale", "en_US", "-hasSeenOnboarding", "YES"]
        app.launch()
        allowWhatItAsks()
        let browse = app.buttons["Browse All"].firstMatch
        XCTAssertTrue(browse.waitForExistence(timeout: 20), "모아보기 단추가 없다")
        browse.tap()
        let book = app.buttons.matching(NSPredicate(format: "label CONTAINS 'My Book'")).firstMatch
        XCTAssertTrue(book.waitForExistence(timeout: 10), "첫 수집함 이름이 영어가 아니다")
    }

    /// 새로 깔았으면 카메라 · 위치를 묻는다. 둘 다 둘째 단추가 허용이다.
    private func allowWhatItAsks() {
        let ask = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        for _ in 0..<2 where ask.waitForExistence(timeout: 5) { ask.buttons.element(boundBy: 1).tap() }
    }
}
