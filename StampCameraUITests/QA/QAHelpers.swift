import XCTest

/// QA 공용 도우미. 화면 계층을 로그로, 스크린샷을 첨부로 남긴다.
extension XCTestCase {
    func qaLaunch(lang: String = "ko", locale: String = "ko_KR", extra: [String] = [], reset: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-AppleLanguages", "(\(lang))", "-AppleLocale", locale] + extra
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        sleep(3) // 앱이 마지막 화면을 되살리는 시간
        return app
    }

    func qaDump(_ app: XCUIApplication, _ name: String) {
        print("===QADUMP \(name) BEGIN===")
        print(app.debugDescription)
        print("===QADUMP \(name) END===")
        qaShot(name)
    }

    func qaShot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    /// 시스템 권한 알림(카메라 · 사진 · 위치 등)을 허용 쪽으로 닫는다.
    func qaAllowSystemAlerts() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for _ in 0..<4 {
            let alert = springboard.alerts.firstMatch
            guard alert.waitForExistence(timeout: 2) else { return }
            let labels = ["허용", "확인", "Allow", "OK", "앱을 사용하는 동안 허용", "Allow While Using App", "전체 접근 허용", "Allow Full Access"]
            var tapped = false
            for l in labels where alert.buttons[l].firstMatch.exists {
                alert.buttons[l].firstMatch.tap(); tapped = true; break
            }
            if !tapped { alert.buttons.element(boundBy: alert.buttons.count - 1).tap() }
        }
    }
}

extension XCTestCase {
    /// 어느 화면에 있든 카메라(첫 화면)로 돌아온다. 앱이 마지막 화면을 기억해 다시 켜기 때문.
    func qaGoCamera(_ app: XCUIApplication) {
        for _ in 0..<8 {
            if app.navigationBars.count == 0 && app.sheets.count == 0 && app.buttons["촬영"].isHittable { return }
            if app.buttons["다시 찍기"].exists && app.buttons["다시 찍기"].isHittable { app.buttons["다시 찍기"].tap(); sleep(1); continue }
            var closed = false
            // 앱의 알림창(예: '구매 복원 — 요청이 취소됨')은 확인으로 닫는다
            for l in ["확인", "OK"] where app.alerts.buttons[l].firstMatch.exists { app.alerts.buttons[l].firstMatch.tap(); sleep(1); closed = true; break }
            if closed { continue }
            for l in ["닫기", "Close", "나중에", "Not Now", "Later", "완료", "Done"] {
                let b = app.buttons[l].firstMatch
                if b.exists && b.isHittable { b.tap(); sleep(1); closed = true; break }
            }
            if closed { continue }
            let back = app.navigationBars.buttons["BackButton"].firstMatch
            if back.exists && back.isHittable { back.tap(); sleep(1); continue }
            for l in ["카메라", "Camera", "완료", "Done", "닫기", "Close", "취소", "Cancel"] {
                let b = app.navigationBars.buttons[l].firstMatch
                if b.exists && b.isHittable { b.tap(); sleep(1); break }
            }
            if app.navigationBars.count > 0 { app.swipeDown(velocity: .fast); sleep(1) }
        }
    }

    /// 카메라에서 셔터를 꾹 눌러 스티커 한 장을 뜯고 담는다. 담은 뒤 '모아보기' 의 장 수를 돌려준다.
    @discardableResult
    func qaPunchAndSave(_ app: XCUIApplication, saveLabelSuffix: String = "담기") -> Int {
        qaGoCamera(app)
        app.buttons["촬영"].press(forDuration: 1.5)
        let save = app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", saveLabelSuffix)).firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 15), "뜯은 뒤 담기 버튼이 나와야 한다")
        let before = Int(((app.buttons["모아보기"].firstMatch.value as? String) ?? "").filter(\.isNumber)) ?? -1
        save.tap()
        // 장 수가 바뀔 때까지 최대 10초 기다린다
        for _ in 0..<10 {
            sleep(1)
            let now = Int(((app.buttons["모아보기"].firstMatch.value as? String) ?? "").filter(\.isNumber)) ?? -1
            if now != before { break }
        }
        return qaStackCount(app)
    }

    /// 카메라 화면 '모아보기' 버튼 값("3장" · "3 stickers")에서 숫자만 꺼낸다.
    /// 값이 몇 초 늦게 바뀌므로 두 번 연속 같은 값이 나올 때까지 기다린다.
    func qaStackCount(_ app: XCUIApplication) -> Int {
        func read() -> Int { Int(((app.buttons["모아보기"].firstMatch.value as? String) ?? "").filter(\.isNumber)) ?? -1 }
        var last = read()
        for _ in 0..<6 {
            sleep(2)
            let now = read()
            if now == last { return now }
            last = now
        }
        return last
    }

    func qaRelaunch(_ app: XCUIApplication) {
        app.terminate()
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        sleep(3)
    }
}

extension XCTestCase {
    /// 카메라 → 모아보기 → 수집함 목록(맨 위)까지 간다. 모아보기는 마지막에 본 수집함을 바로 열 수 있다.
    func qaOpenCollectionList(_ app: XCUIApplication) {
        qaGoCamera(app)
        app.buttons["모아보기"].firstMatch.tap()
        sleep(2)
        for _ in 0..<3 {
            let back = app.navigationBars.buttons["BackButton"].firstMatch
            if back.exists && back.isHittable { back.tap(); sleep(1) } else { break }
        }
    }
}
