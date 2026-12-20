//
//  StickerShelf.swift
//  StampCamera · StickerWidget
//
//  앱이 메시지 · 키보드와 나누려고 앱 그룹에 둔 스티커 그림(→ ContentView.syncStickers)을 위젯도 읽는다.
//

import ImageIO
import UIKit

struct ShelfSticker: Identifiable, Equatable {
    /// 앱의 스티커 id ("<epoch_ms>.png")
    let id: String
    let file: URL

    /// 누르면 앱이 이 스티커를 연다 (→ CameraLaunchRouter.handle)
    var openURL: URL { URL(string: "kkuk://stamp/\(id)")! }

    /// 위젯은 메모리가 적어 줄여서 읽는다. 움직이는 스티커는 첫 장만.
    func image(maxPixel: CGFloat) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixel,
              ] as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }
}

enum StickerShelf {
    static var folder: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.devkoan.StampCamera")?
            .appendingPathComponent("Stickers", isDirectory: true)
    }

    /// 최근에 찍은 것부터. 파일 이름은 "<epoch_ms>.png.s9.png" 꼴이다.
    static func recent(_ limit: Int, in folder: URL? = StickerShelf.folder) -> [ShelfSticker] {
        guard let folder, let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return [] }
        return files.compactMap { file -> (Int, ShelfSticker)? in
            let parts = file.lastPathComponent.split(separator: ".")
            guard parts.count >= 3, let time = Int(parts[0]), ["png", "gif"].contains(file.pathExtension.lowercased()) else { return nil }
            return (time, ShelfSticker(id: parts.dropLast(2).joined(separator: "."), file: file))
        }
        .sorted { $0.0 > $1.0 }
        .prefix(limit)
        .map(\.1)
    }
}
