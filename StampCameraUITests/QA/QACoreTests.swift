import XCTest

/// 스토어에 약속한 핵심 기능과 저장을 사용자 손길대로 따라간다. 한국어로 고정해 문구로 찾는다.
final class QACoreTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = qaLaunch()
        qaAllowSystemAlerts()
        qaGoCamera(app)
    }

    // MARK: 도우미

    /// 방금 담은 스티커('새 스티커' 표시)가 있는 '내 수집함' 을 열고 그 스티커를 돌려준다.
    func openNewestSticker() -> XCUIElement {
        qaOpenCollectionList(app)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH '모으는 중'")).firstMatch.tap()
        sleep(2)
        let newest = lastSticker()
        XCTAssertTrue(newest.label.hasSuffix("새 스티커"), "방금 담은 스티커가 수집함 맨 끝에 '새 스티커' 로 보여야 한다: \(newest.label)")
        return newest
    }

    /// 지금 열린 수집함 격자에서 가장 나중 칸(가장 최근에 담은 것). 격자는 오래된 것부터 놓인다.
    func lastSticker() -> XCUIElement {
        let q = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '스티커,'"))
        XCTAssertTrue(q.firstMatch.waitForExistence(timeout: 5))
        for _ in 0..<6 { app.swipeUp(); usleep(300_000) }
        let all = q.allElementsBoundByIndex.filter { $0.isHittable }
        return all.max { ($0.frame.minY, $0.frame.minX) < ($1.frame.minY, $1.frame.minX) }!
    }

    func openEditOfNewest() {
        openNewestSticker().tap()
        sleep(2)
        XCTAssertTrue(app.buttons["편집"].waitForExistence(timeout: 5))
        app.buttons["편집"].tap()
        sleep(2)
    }

    /// 스티커 한 장의 편집 화면을 찾아 연다(라벨로 찾음).
    func openEdit(matching predicate: NSPredicate) {
        let s = app.buttons.matching(predicate).firstMatch
        XCTAssertTrue(s.waitForExistence(timeout: 5))
        s.tap(); sleep(2)
        app.buttons["편집"].tap(); sleep(2)
    }

    func myCollectionCount() -> Int {
        qaOpenCollectionList(app)
        let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '모으는 중'")).firstMatch
        guard card.waitForExistence(timeout: 5) else { return -1 }
        let last = card.label.components(separatedBy: ", ").last ?? ""
        return Int(last.filter(\.isNumber)) ?? -1
    }

    // MARK: 1. 뜯기 → 담기 → 수집함

    func testPunchAndSaveShowsInCollection() {
        let before = qaStackCount(app)
        let after = qaPunchAndSave(app)
        qaDump(app, "core-punch-aftersave")
        sleep(3)
        print("QADIAG punch before=\(before) after=\(after) after+3s=\(qaStackCount(app))")
        qaOpenCollectionList(app)
        qaDump(app, "core-punch-list")
        qaGoCamera(app)
        XCTAssertEqual(after, before + 1, "담은 뒤 모아보기 장 수가 하나 늘어야 한다")
        XCTAssertEqual(myCollectionCount(), after, "수집함 카드의 장 수가 모아보기와 같아야 한다")
        _ = openNewestSticker()
    }

    // MARK: 2. 저장 — 다시 켠 뒤에도 남는가

    func testSavedStickerSurvivesRelaunch() {
        let after = qaPunchAndSave(app)
        qaRelaunch(app)
        qaGoCamera(app)
        XCTAssertEqual(qaStackCount(app), after, "강제 종료 후 다시 켜도 장 수가 같아야 한다")
        XCTAssertEqual(myCollectionCount(), after)
    }

    func testMemoIsSavedAndSearchable() {
        qaPunchAndSave(app)
        openEditOfNewest()
        let memo = "큐에이\(Int(Date().timeIntervalSince1970) % 100000)"
        let field = app.textFields.matching(NSPredicate(format: "placeholderValue != '스티커에 넣을 글자'")).allElementsBoundByIndex.last!
        app.swipeUp(); sleep(1)
        field.tap(); sleep(1)
        field.typeText(memo)
        app.navigationBars.buttons["완료"].firstMatch.tap()
        sleep(2)
        qaRelaunch(app)
        qaOpenCollectionList(app)
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap(); search.typeText(memo); sleep(2)
        qaDump(app, "core-memo-search")
        let found = app.buttons.matching(NSPredicate(format: "label == %@", memo)).count
        XCTAssertGreaterThanOrEqual(found, 1, "다시 켠 뒤 한 마디('\(memo)')로 찾으면 그 스티커가 나와야 한다")
    }

    func testBorderAndStickerTextPersist() {
        qaPunchAndSave(app)
        openEditOfNewest()
        app.buttons["보통"].tap(); sleep(1)
        let text = "QA\(Int(Date().timeIntervalSince1970) % 10000)"
        let tf = app.textFields.matching(NSPredicate(format: "placeholderValue == '스티커에 넣을 글자'")).firstMatch
        tf.tap(); tf.typeText(text)
        qaShot("core-text-typed")
        app.buttons["넣기"].firstMatch.tap(); sleep(1) // 글자 옆 '넣기' 로 붙인다
        app.navigationBars.buttons["완료"].firstMatch.tap()
        sleep(2)
        // 다시 켜기 전에 같은 스티커를 다시 열어 본다(완료에서 사라지는지, 다시 켤 때 사라지는지 가른다)
        app.buttons["편집"].firstMatch.tap(); sleep(2)
        let tfBefore = app.textFields.matching(NSPredicate(format: "placeholderValue == '스티커에 넣을 글자'")).firstMatch
        qaShot("core-text-reopen")
        XCTAssertEqual(tfBefore.value as? String, text, "완료를 누른 뒤 다시 열어도 스티커 글자가 남아 있어야 한다")
        app.navigationBars.buttons["완료"].firstMatch.tap(); sleep(1)
        qaRelaunch(app)
        qaOpenCollectionList(app)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH '모으는 중'")).firstMatch.tap(); sleep(2)
        lastSticker().tap(); sleep(2)
        app.buttons["편집"].tap(); sleep(2)
        qaDump(app, "core-border-after")
        XCTAssertTrue(app.buttons["보통"].isSelected, "다시 켠 뒤에도 테두리 '보통' 이 골라져 있어야 한다")
        let tf2 = app.textFields.matching(NSPredicate(format: "placeholderValue == '스티커에 넣을 글자'")).firstMatch
        XCTAssertEqual(tf2.value as? String, text, "다시 켠 뒤에도 스티커 글자가 남아 있어야 한다")
    }

    func testColorChoiceExposedAndPersists() {
        qaPunchAndSave(app)
        openEditOfNewest()
        app.buttons["세피아"].tap(); sleep(1)
        qaShot("core-color-sepia")
        // 화면에는 테두리로 보이지만 VoiceOver 에 '선택됨' 이 알려지는지 본다(테두리 버튼은 알려짐)
        XCTAssertTrue(app.buttons["세피아"].isSelected, "고른 색감(세피아)이 VoiceOver 에 '선택됨' 으로 알려져야 한다")
    }

    /// 색감이 다시 켠 뒤에도 남는지는 화면 그림으로 본다(선택 표시가 접근성에 없어서).
    func testColorPersistsVisually() {
        qaPunchAndSave(app)
        openEditOfNewest()
        app.buttons["흑백"].tap(); sleep(1)
        app.navigationBars.buttons["완료"].firstMatch.tap(); sleep(2)
        qaRelaunch(app)
        qaOpenCollectionList(app)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH '모으는 중'")).firstMatch.tap(); sleep(2)
        lastSticker().tap(); sleep(2)
        app.buttons["편집"].tap(); sleep(2)
        qaShot("core-color-after-relaunch") // 흑백 칸에 테두리가 있어야 한다 — 사람이 그림으로 확인
    }

    func testDeleteSurvivesRelaunch() {
        let after = qaPunchAndSave(app)
        _ = openNewestSticker()
        app.buttons["선택"].tap(); sleep(1)
        lastSticker().tap()
        sleep(1)
        app.buttons["삭제"].firstMatch.tap(); sleep(2)
        qaDump(app, "core-delete-confirm")
        // 확인 창이 있으면 파괴적 버튼을 누른다
        for l in ["삭제", "지우기", "1장 삭제"] {
            let b = app.sheets.buttons[l].firstMatch.exists ? app.sheets.buttons[l].firstMatch : app.alerts.buttons[l].firstMatch
            if b.exists { b.tap(); break }
        }
        let confirm = app.buttons.matching(NSPredicate(format: "label CONTAINS '삭제' AND NOT (label == '삭제')")).firstMatch
        if confirm.exists && confirm.isHittable { confirm.tap() }
        sleep(2)
        qaGoCamera(app)
        XCTAssertEqual(qaStackCount(app), after - 1, "지운 뒤 장 수가 하나 줄어야 한다")
        qaRelaunch(app)
        qaGoCamera(app)
        XCTAssertEqual(qaStackCount(app), after - 1, "다시 켠 뒤에도 지운 스티커가 돌아오면 안 된다")
    }

    func testNewCollectionPersists() {
        qaOpenCollectionList(app)
        let name = "QA함\(Int(Date().timeIntervalSince1970) % 10000)"
        app.buttons["새 수집함"].tap(); sleep(1)
        let tf = app.alerts.textFields.firstMatch
        XCTAssertTrue(tf.waitForExistence(timeout: 5))
        tf.typeText(name)
        app.alerts.buttons["만들기"].tap(); sleep(2)
        qaDump(app, "core-newcol-after")
        qaRelaunch(app)
        qaOpenCollectionList(app)
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), "다시 켠 뒤에도 새 수집함 '\(name)' 이 목록에 있어야 한다")
        card.tap(); sleep(2)
        deleteOpenCollection()
    }

    /// 지금 열린 수집함을 '더 보기 → 수집함 삭제' 로 지운다(뒷정리).
    func deleteOpenCollection() {
        app.buttons["더 보기"].firstMatch.tap(); sleep(1)
        app.buttons["수집함 삭제"].firstMatch.tap(); sleep(1)
        qaDump(app, "core-delcol-confirm")
        let c = app.buttons.matching(NSPredicate(format: "label CONTAINS '삭제' AND NOT (label == '수집함 삭제')")).firstMatch
        if c.waitForExistence(timeout: 3) { c.tap() }
        sleep(2)
    }

    /// 새 수집함을 만든 바로 뒤에 처음 담아도 장 수가 바로 맞아야 한다(첫 실행에서 어긋남을 봄).
    /// '넣기' 를 누르지 않고 완료하면 쓴 글자가 어떻게 되는지 기록만 한다(설계인지 버그인지 사람이 가른다).
    func testStickerTextWithoutApplyIsKeptOrWarned() {
        qaPunchAndSave(app)
        openEditOfNewest()
        let tf = app.textFields.matching(NSPredicate(format: "placeholderValue == '스티커에 넣을 글자'")).firstMatch
        tf.tap(); tf.typeText("넣기안누름")
        app.navigationBars.buttons["완료"].firstMatch.tap(); sleep(2)
        let warned = app.alerts.count + app.sheets.count > 0
        if !warned {
            app.buttons["편집"].firstMatch.tap(); sleep(2)
            let v = app.textFields.matching(NSPredicate(format: "placeholderValue == '스티커에 넣을 글자'")).firstMatch.value as? String
            print("QADIAG 넣기 없이 완료 → 다시 열면 글자='\(v ?? "nil")'")
        }
    }

    func testFirstSaveIntoNewCollectionUpdatesCount() {
        qaOpenCollectionList(app)
        let name = "QA함\(Int(Date().timeIntervalSince1970) % 10000)"
        app.buttons["새 수집함"].tap(); sleep(1)
        app.alerts.textFields.firstMatch.typeText(name)
        app.alerts.buttons["만들기"].tap(); sleep(2)
        qaGoCamera(app)
        let before = qaStackCount(app)
        let after = qaPunchAndSave(app)
        qaShot("core-newcol-firstsave")
        XCTAssertEqual(after, before + 1, "새 수집함에 처음 담은 뒤 모아보기 장 수가 하나 늘어야 한다")
        qaOpenCollectionList(app)
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        XCTAssertTrue(card.label.hasSuffix("1장"), "새 수집함 카드가 1장이어야 한다: \(card.label)")
        card.tap(); sleep(2)
        deleteOpenCollection()
        qaGoCamera(app)
        print("QADIAG after deleting collection with 1 sticker stack=\(qaStackCount(app)) before=\(before)")
    }

    func testAutoplaySettingPersists() {
        app.buttons["설정"].tap(); sleep(2)
        let sw = app.switches["움직임 자동 재생"].firstMatch
        XCTAssertTrue(sw.waitForExistence(timeout: 5))
        let before = sw.value as? String
        sw.switches.firstMatch.tap(); sleep(1)
        let changed = app.switches["움직임 자동 재생"].firstMatch.value as? String
        XCTAssertNotEqual(before, changed, "스위치를 누르면 값이 바뀌어야 한다")
        qaRelaunch(app)
        qaGoCamera(app)
        app.buttons["설정"].tap(); sleep(2)
        let sw2 = app.switches["움직임 자동 재생"].firstMatch
        XCTAssertEqual(sw2.value as? String, changed, "다시 켠 뒤에도 바꾼 설정이 남아야 한다")
        sw2.switches.firstMatch.tap() // 원래대로
        sleep(1)
    }
}
