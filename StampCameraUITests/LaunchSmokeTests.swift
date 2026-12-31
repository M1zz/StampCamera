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
        // 새로 깔았으면 카메라 · 위치를 묻는다: 오른쪽 · 가운데가 허용
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for _ in 0..<2 {
            let ask = springboard.alerts.firstMatch
            if ask.waitForExistence(timeout: 5) { ask.buttons.element(boundBy: 1).tap() }
        }
        for _ in 0..<2 {
            app.terminate()
            app.launch()
            let browse = app.buttons["모아보기"].firstMatch
            XCTAssertTrue(browse.waitForExistence(timeout: 10), "카메라 화면이 안 나온다")
            browse.tap()
            XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 5), "모아보기를 눌렀는데 열리지 않는다")
        }
    }
}
