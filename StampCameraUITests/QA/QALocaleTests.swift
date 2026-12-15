import XCTest

/// 언어마다 주요 화면을 돈다. 문구가 아니라 자리 · 아이콘 식별자로 찾는다.
/// 화면 계층(QADUMP)과 스크린샷을 남기고, 글 검사는 덤프로 한다.
final class QALocaleTests: XCTestCase {
    func btn(_ app: XCUIApplication, icon: String) -> XCUIElement {
        let direct = app.buttons.matching(identifier: icon).firstMatch
        if direct.exists { return direct }
        return app.buttons.containing(.image, identifier: icon).firstMatch
    }

    /// 아무 언어에서나 카메라로 돌아간다.
    func goCamera(_ app: XCUIApplication) {
        for _ in 0..<8 {
            if app.navigationBars.count == 0 && app.sheets.count == 0 && btn(app, icon: "gearshape").isHittable { return }
            let x = btn(app, icon: "xmark.circle.fill")
            if x.exists && x.isHittable { x.tap(); sleep(1); continue }
            let back = app.navigationBars.buttons["BackButton"].firstMatch
            if back.exists && back.isHittable { back.tap(); sleep(1); continue }
            if let nav = app.navigationBars.allElementsBoundByIndex.last {
                let bs = nav.buttons.allElementsBoundByIndex.filter { $0.isHittable }
                // 왼쪽 끝(카메라 · 나중에) 또는 오른쪽 끝(완료)
                if let b = bs.min(by: { $0.frame.minX < $1.frame.minX }), b.frame.minX < 80 { b.tap(); sleep(1); continue }
                if let b = bs.max(by: { $0.frame.minX < $1.frame.minX }) { b.tap(); sleep(1); continue }
            }
            app.swipeDown(velocity: .fast); sleep(1)
        }
    }

    func stackButton(_ app: XCUIApplication) -> XCUIElement {
        // 카메라 화면 왼쪽 아래 모아보기
        app.buttons.allElementsBoundByIndex.filter { $0.isHittable && $0.frame.minX < 40 && $0.frame.minY > 780 && $0.frame.minY < 830 }.first!
    }

    func walkOnboardingIfShown(_ app: XCUIApplication, _ tag: String) {
        // 첫 화면: 가운데 큰 사진 버튼
        let big = app.buttons.allElementsBoundByIndex.filter { $0.isHittable && $0.frame.height > 300 }
        guard let dog = big.first else { return }
        qaDump(app, "\(tag)-ob-1")
        dog.tap(); sleep(4)
        qaDump(app, "\(tag)-ob-2")
        for i in 3...6 {
            let bottom = app.buttons.allElementsBoundByIndex.filter { $0.isHittable }.max { $0.frame.maxY < $1.frame.maxY }
            if btn(app, icon: "camera.fill").exists { break }
            bottom?.tap(); sleep(3)
            qaDump(app, "\(tag)-ob-\(i)")
        }
        let cam = btn(app, icon: "camera.fill")
        if cam.exists { cam.tap(); sleep(2); qaAllowSystemAlerts(); sleep(2) }
    }

    func walk(lang: String, locale: String, tag: String) {
        let app = qaLaunch(lang: lang, locale: locale)
        walkOnboardingIfShown(app, tag)
        qaAllowSystemAlerts()
        goCamera(app)
        XCTAssertTrue(btn(app, icon: "gearshape").waitForExistence(timeout: 10), "[\(tag)] 카메라 화면이 떠야 한다")
        qaDump(app, "\(tag)-camera")

        // 뜯기 후보 화면
        app.buttons.allElementsBoundByIndex.filter { $0.isHittable && $0.frame.width > 70 && $0.frame.width < 90 && $0.frame.minY > 780 }.first?.press(forDuration: 1.5)
        sleep(5)
        qaDump(app, "\(tag)-candidate")
        // 오른쪽 아래 '담기' 로 담는다(편집 화면까지 보려면 스티커가 있어야 한다)
        let save = app.buttons.allElementsBoundByIndex.filter { $0.isHittable && $0.frame.minX > 290 && $0.frame.minY > 825 }.first
        XCTAssertNotNil(save, "[\(tag)] 뜯은 뒤 담기 버튼이 있어야 한다")
        save?.tap(); sleep(3)
        qaDump(app, "\(tag)-saved")

        // 설정 3쪽
        btn(app, icon: "gearshape").tap(); sleep(2)
        qaDump(app, "\(tag)-settings-1")
        app.swipeUp(); sleep(1); qaDump(app, "\(tag)-settings-2")
        app.swipeUp(); sleep(1); qaDump(app, "\(tag)-settings-3")
        // 요금제 화면
        app.swipeDown(); app.swipeDown(); sleep(1)
        let plans = btn(app, icon: "sparkles")
        if plans.exists { plans.tap(); sleep(3); qaDump(app, "\(tag)-paywall-1"); app.swipeUp(); sleep(1); qaDump(app, "\(tag)-paywall-2") }
        goCamera(app)

        // 수집함 목록 → 수집함 → 스티커 → 편집
        stackButton(app).tap(); sleep(2)
        for _ in 0..<3 { let b = app.navigationBars.buttons["BackButton"].firstMatch; if b.exists { b.tap(); sleep(1) } }
        qaDump(app, "\(tag)-collections")
        let card = app.buttons.allElementsBoundByIndex.filter { $0.isHittable && $0.frame.width > 150 && $0.frame.height > 140 }.first
        card?.tap(); sleep(2)
        qaDump(app, "\(tag)-collection")
        btn(app, icon: "ellipsis.circle").tap(); sleep(1)
        qaDump(app, "\(tag)-collection-menu")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.6)).tap(); sleep(1)
        let sticker = app.buttons.allElementsBoundByIndex.filter { $0.isHittable && $0.frame.width > 100 && $0.frame.width < 130 && $0.frame.minY > 120 }.first
        sticker?.tap(); sleep(2)
        qaDump(app, "\(tag)-sticker")
        btn(app, icon: "pencil").tap(); sleep(2)
        qaDump(app, "\(tag)-edit-1")
        app.swipeUp(); sleep(1); qaDump(app, "\(tag)-edit-2")
        goCamera(app)
    }

    /// 영어로 처음 깐 앱의 기본 수집함 이름이 한국어로 남지 않아야 한다.
    /// (앱을 지우고 영어로 처음 켠 뒤에 돌려야 의미가 있다 — 이번 실행에서 그렇게 했다)
    func testEnglishDefaultCollectionName() {
        let app = qaLaunch(lang: "en-US", locale: "en_US")
        goCamera(app)
        stackButton(app).tap(); sleep(2)
        for _ in 0..<3 { let b = app.navigationBars.buttons["BackButton"].firstMatch; if b.exists { b.tap(); sleep(1) } }
        let cards = app.buttons.allElementsBoundByIndex.filter { $0.frame.width > 150 && $0.frame.height > 140 }.map(\.label)
        let hangul = cards.filter { $0.range(of: "[가-힣]", options: .regularExpression) != nil }
        qaShot("en-default-collection")
        XCTAssertTrue(hangul.isEmpty, "영어 화면의 기본 수집함 이름이 한국어다: \(hangul)")
    }

    func testEnglishUS() { walk(lang: "en-US", locale: "en_US", tag: "en") }
    func testKorean() { walk(lang: "ko", locale: "ko_KR", tag: "ko") }
}
