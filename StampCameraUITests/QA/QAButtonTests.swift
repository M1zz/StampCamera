import XCTest

/// 주요 화면의 버튼을 하나씩 눌러 반응 없음 · 죽음 · 막다른 화면을 잡는다.
/// 결제 확정 · 전체 삭제 · 바깥 링크(리뷰 · 약관 · 한땀)는 누르지 않는다.
final class QAButtonTests: XCTestCase {
    var app: XCUIApplication!
    var problems: [String] = []

    override func setUp() {
        continueAfterFailure = true
        app = qaLaunch()
        qaGoCamera(app)
    }

    /// 계층에서 주소를 뺀 글 — 화면이 바뀌었는지 비교용
    func signature() -> String {
        app.debugDescription.replacingOccurrences(of: "0x[0-9a-f]+", with: "", options: .regularExpression)
            .components(separatedBy: "\n").filter { !$0.contains(" t = ") }.joined(separator: "\n")
    }

    func openSettings() { qaGoCamera(app); app.buttons["설정"].tap(); sleep(2) }
    func openList() { qaOpenCollectionList(app) }
    func openCollection() { openList(); app.buttons.matching(NSPredicate(format: "label BEGINSWITH '모으는 중'")).firstMatch.tap(); sleep(2) }
    func openSticker() { openCollection(); app.buttons.matching(NSPredicate(format: "label BEGINSWITH '스티커,'")).firstMatch.tap(); sleep(2) }
    func openEdit() { openSticker(); app.buttons["편집"].tap(); sleep(2) }
    func openCandidate() { qaGoCamera(app); app.buttons["촬영"].press(forDuration: 1.5); sleep(5) }

    /// 화면을 열고, 버튼을 누르고, 반응 · 살아 있음 · 카메라로 돌아올 수 있음을 본다.
    func check(_ screen: String, _ open: () -> Void, _ find: () -> XCUIElement, name: String, scroll: Int = 0) {
        open()
        for _ in 0..<scroll { app.swipeUp(); sleep(1) }
        let b = find()
        guard b.waitForExistence(timeout: 4) else { print("QABTN \(screen) | \(name) | notfound"); return }
        if !b.isHittable { app.swipeUp(); sleep(1) }
        let before = signature()
        b.tap(); sleep(3)
        qaAllowSystemAlertsQuiet()
        var result = "ok"
        if app.state != .runningForeground {
            // 다른 앱(공유 · 파일 등)으로 넘어간 것인지, 죽은 것인지
            result = app.state == .notRunning ? "CRASH" : "left-app(\(app.state.rawValue))"
            if app.state == .notRunning { qaShot("btn-crash-\(name)") }
            app.activate(); sleep(2)
        } else if signature() == before {
            result = "NO-RESPONSE"; qaShot("btn-noresp-\(name)")
        }
        qaShot("btn-\(screen)-\(name)")
        // 돌아오기
        for _ in 0..<2 { app.swipeDown(velocity: .fast); sleep(1) }
        for l in ["취소", "Cancel", "닫기"] { let c = app.buttons[l].firstMatch; if c.exists && c.isHittable { c.tap(); sleep(1); break } }
        qaGoCamera(app)
        if !(app.navigationBars.count == 0 && app.buttons["촬영"].isHittable) {
            result += " DEAD-END?"; qaShot("btn-deadend-\(name)")
            app.terminate(); app.launch(); sleep(3)
        }
        print("QABTN \(screen) | \(name) | \(result)")
        if result != "ok" && !result.hasPrefix("left-app") { problems.append("\(screen)/\(name): \(result)") }
    }

    func qaAllowSystemAlertsQuiet() {
        let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        // 시스템 창(Apple 계정 로그인 등)은 앱 바깥 일 — 기록하고 취소로 닫는다
        if sb.alerts.firstMatch.exists {
            qaShot("btn-systemalert"); print("QABTN system alert: \(sb.alerts.firstMatch.label)")
            for l in ["취소", "Cancel"] where sb.alerts.buttons[l].firstMatch.exists { sb.alerts.buttons[l].firstMatch.tap(); sleep(1); break }
        }
    }

    func testCameraButtons() {
        check("camera", { self.qaGoCamera(self.app) }, { self.app.buttons["카메라 전환"] }, name: "카메라전환")
        app.buttons["카메라 전환"].tap(); sleep(1) // 원래대로
        check("camera", { self.qaGoCamera(self.app) }, { self.app.staticTexts["2"] }, name: "줌2")
        check("camera", { self.qaGoCamera(self.app) }, { self.app.staticTexts["0.5"] }, name: "줌0.5")
        app.staticTexts.matching(NSPredicate(format: "label == '1' OR label == '1×'")).firstMatch.tap()
        check("candidate", openCandidate, { self.app.buttons["움직임"] }, name: "움직임")
        check("candidate", openCandidate, { self.app.buttons["수집함"].firstMatch }, name: "수집함고르기")
        check("candidate", openCandidate, { self.app.buttons["다시 찍기"] }, name: "다시찍기")
        check("candidate", openCandidate, { self.app.buttons["스티커 후보 1"].firstMatch }, name: "후보끄고켜기")
        XCTAssertTrue(problems.isEmpty, problems.joined(separator: "; "))
    }

    func testSettingsButtons() {
        for (n, s) in [("Plus · Pro 보기", 0), ("구매 복원", 0), ("메시지·키보드에서 쓰기", 1), ("종이 스티커로 인쇄하기", 1),
                       ("파일에서 가져오기", 1), ("피드백 보내기", 1), ("Siri와 단축어", 2), ("백업 및 복원", 2), ("앞으로 만들 기능", 2)] {
            check("settings", openSettings, { self.app.buttons[n].firstMatch }, name: n, scroll: s)
        }
        for n in ["친구에게", "응원", "선물"] {
            check("settings", openSettings, { self.app.buttons.matching(NSPredicate(format: "label CONTAINS %@", n)).firstMatch }, name: n, scroll: 3)
        }
        XCTAssertTrue(problems.isEmpty, problems.joined(separator: "; "))
    }

    func testCollectionButtons() {
        check("list", openList, { self.app.buttons["지도"] }, name: "지도")
        check("list", openList, { self.app.buttons["새 수집함"] }, name: "새수집함")
        check("list", openList, { self.app.buttons["사진에서 가져오기"] }, name: "사진가져오기")
        check("collection", openCollection, { self.app.buttons.containing(.image, identifier: "line.3.horizontal.decrease.circle").firstMatch }, name: "필터")
        check("collection", openCollection, { self.app.buttons["선택"] }, name: "선택")
        for n in ["이름 변경", "자유롭게 꾸미기", "수집함 통째로 보내기", "이미지로 공유", "인쇄 가이드"] {
            check("collection-menu", { self.openCollection(); self.app.buttons["더 보기"].firstMatch.tap(); sleep(1) }, { self.app.buttons[n].firstMatch }, name: n)
        }
        XCTAssertTrue(problems.isEmpty, problems.joined(separator: "; "))
    }

    /// 복사를 누른 바로 뒤 알림이 뜨는지(0.3초 · 1초) 본다.
    func testCopyGivesFeedback() {
        openSticker()
        let before = Set(app.staticTexts.allElementsBoundByIndex.map(\.label))
        app.buttons["복사"].firstMatch.tap()
        usleep(300_000)
        let quick = Set(app.staticTexts.allElementsBoundByIndex.map(\.label)).subtracting(before)
        qaShot("btn-copy-0.3s")
        sleep(1)
        let later = Set(app.staticTexts.allElementsBoundByIndex.map(\.label)).subtracting(before)
        print("QABTN copy new texts 0.3s=\(quick) 1.3s=\(later)")
        XCTAssertFalse(quick.union(later).isEmpty, "복사를 누르면 '복사했어요' 같은 알림이 보여야 한다")
    }

    func testStickerButtons() {
        check("sticker", openSticker, { self.app.buttons["전체사진"] }, name: "전체사진")
        // 복사는 알림이 1초 안에 사라져 이 방식으로 못 잡는다 — testCopyGivesFeedback 이 따로 본다
        check("sticker", openSticker, { self.app.buttons["공유"].firstMatch }, name: "공유")
        check("edit", openEdit, { self.app.buttons["태그"].firstMatch }, name: "태그")
        check("edit", openEdit, { self.app.switches["움직이는 스티커"].switches.firstMatch }, name: "움직이는스티커")
        check("edit", openEdit, { self.app.buttons.matching(NSPredicate(format: "label CONTAINS '내 수집함'")).firstMatch }, name: "수집함옮기기", scroll: 1)
        check("edit", openEdit, { self.app.buttons["잠김, 펀칭 Plus에서 열려요, 빛바램"] }, name: "잠긴색감")
        XCTAssertTrue(problems.isEmpty, problems.joined(separator: "; "))
    }
}
