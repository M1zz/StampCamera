import XCTest

/// '사진 앱에서 가져오기' — 사진 보관함의 사진으로 스티커를 만들어 수집함에 담는다.
final class QAImportTests: XCTestCase {
    func testImportFromPhotos() {
        let app = qaLaunch()
        qaGoCamera(app)
        let before = qaStackCount(app)
        qaOpenCollectionList(app)
        app.buttons["사진에서 가져오기"].tap(); sleep(3)
        qaAllowSystemAlerts()
        let first = app.images.matching(NSPredicate(format: "identifier == 'PXGGridLayout-Info'")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 10), "사진 고르기 창이 떠야 한다")
        first.tap(); sleep(2)
        qaDump(app, "imp-1-afterpick")
        // 고르기 창에 '추가/완료' 가 있으면 누른다
        for l in ["추가", "완료", "Add", "Done"] {
            let b = app.navigationBars.buttons[l].firstMatch
            if b.exists && b.isHittable { b.tap(); break }
        }
        sleep(4)
        let cand = app.buttons["스티커 후보 1"].firstMatch
        XCTAssertTrue(cand.waitForExistence(timeout: 15), "가져온 사진에서 스티커 후보가 나와야 한다")
        cand.tap(); sleep(1)
        qaDump(app, "imp-2-result")
        let save = app.buttons.matching(NSPredicate(format: "label ENDSWITH '담기'")).firstMatch
        XCTAssertTrue(save.isEnabled, "후보를 고르면 담기가 켜져야 한다")
        save.tap(); sleep(3)
        qaDump(app, "imp-3-saved")
        qaGoCamera(app)
        XCTAssertEqual(qaStackCount(app), before + 1, "사진에서 가져온 스티커 한 장이 늘어야 한다")
    }
}
