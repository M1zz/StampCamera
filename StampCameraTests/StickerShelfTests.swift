import XCTest
@testable import StampCamera

final class StickerShelfTests: XCTestCase {
    /// 최근 것부터, 스티커가 아닌 파일은 빼고, 앱의 id 로 되돌린다.
    func testRecentStickersFirst() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        for name in ["1000.png.s9.png", "3000.png.s9.gif", "2000.png.s9.png", "collections.json", ".v7-clearcanvas"] {
            try Data().write(to: folder.appendingPathComponent(name))
        }
        XCTAssertEqual(StickerShelf.recent(2, in: folder).map(\.id), ["3000.png", "2000.png"])
        XCTAssertEqual(StickerShelf.recent(9, in: folder).count, 3)
    }

    @MainActor func testWidgetLinkOpensSticker() {
        let sticker = ShelfSticker(id: "3000.png", file: URL(fileURLWithPath: "/x"))
        CameraLaunchRouter.shared.stampRequest = nil
        CameraLaunchRouter.shared.handle(url: sticker.openURL)
        XCTAssertEqual(CameraLaunchRouter.shared.stampRequest, "3000.png")
        CameraLaunchRouter.shared.stampRequest = nil
    }
}
