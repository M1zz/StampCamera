//
//  StampLibraryTests.swift
//  StampCameraTests
//
//  Siri 의 '최근 스티커 복사' · '스티커 찾기' 는 앱을 열지 않고 수집함 폴더를 바로 읽는다(StampLibrary).
//  가장 최근 것이 맨 뒤에 오고, 움직이는 곁 파일(.live.png)은 스티커로 세지 않으며, 글귀로 찾을 수 있어야 한다.
//

import Testing
import UIKit
@testable import StampCamera

@MainActor
struct StampLibraryTests {

    @Test func latestIsLastAndCaptionIsSearchable() async throws {
        let dir = StampLibrary.directory
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let png = UIGraphicsImageRenderer(size: CGSize(width: 4, height: 4)).pngData { _ in }
        let older = dir.appendingPathComponent("9999999999001.png")
        let newer = dir.appendingPathComponent("9999999999002.png")
        let live = dir.appendingPathComponent("9999999999002.png.live.png")
        let caption = newer.appendingPathExtension("txt")
        defer { for u in [older, newer, live, caption] { try? FileManager.default.removeItem(at: u) } }
        try png.write(to: older)
        try png.write(to: newer)
        try png.write(to: live)
        try "바닷가 고양이".write(to: caption, atomically: true, encoding: .utf8)

        let all = StampLibrary.all()
        #expect(all.last?.id == newer.lastPathComponent)
        #expect(!all.contains { $0.id == live.lastPathComponent })

        let found = try await StampQuery().entities(matching: "고양이")
        #expect(found.map(\.id).contains(newer.lastPathComponent))
        #expect(!found.map(\.id).contains(older.lastPathComponent))
    }
}
