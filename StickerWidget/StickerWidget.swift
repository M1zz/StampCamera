//
//  StickerWidget.swift
//
//  홈 화면: 모은 스티커를 걸어 둔다. 작은 칸은 최근 여덟 장을 세 시간마다 바꿔 걸고, 넓은 칸은 최근 세 장. 무료.
//  누르면 그 스티커가 열린다.
//

import SwiftUI
import WidgetKit

struct ShelfEntry: TimelineEntry {
    let date: Date
    let stickers: [ShelfSticker]
}

struct ShelfProvider: TimelineProvider {
    func placeholder(in context: Context) -> ShelfEntry { ShelfEntry(date: .now, stickers: []) }

    func getSnapshot(in context: Context, completion: @escaping (ShelfEntry) -> Void) {
        completion(ShelfEntry(date: .now, stickers: StickerShelf.recent(context.family == .systemSmall ? 1 : 3)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ShelfEntry>) -> Void) {
        guard context.family == .systemSmall else {
            return completion(Timeline(entries: [ShelfEntry(date: .now, stickers: StickerShelf.recent(3))], policy: .never))
        }
        let recent = StickerShelf.recent(8)
        let entries = recent.enumerated().map { ShelfEntry(date: .now.addingTimeInterval(Double($0) * 3 * 3600), stickers: [$1]) }
        completion(Timeline(entries: entries.isEmpty ? [ShelfEntry(date: .now, stickers: [])] : entries, policy: recent.count > 1 ? .atEnd : .never))
    }
}

struct StickerWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let stickers: [ShelfSticker]

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .containerBackground(.background, for: .widget)
            .widgetURL(stickers.first?.openURL ?? URL(string: "kkuk://camera"))
    }

    @ViewBuilder private var content: some View {
        if stickers.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "camera.fill").font(.title)
                Text("찍은 스티커가 여기 걸려요").font(.subheadline.weight(.semibold)).multilineTextAlignment(.center)
            }
        } else {
            HStack(spacing: 12) {
                ForEach(stickers) { sticker in
                    if family == .systemSmall { picture(sticker) } else { Link(destination: sticker.openURL) { picture(sticker) } }
                }
            }
        }
    }

    private func picture(_ sticker: ShelfSticker) -> some View {
        Image(uiImage: sticker.image(maxPixel: 420) ?? UIImage())
            .resizable().scaledToFit()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityLabel(Text("내 스티커"))
    }
}

@main
struct StickerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "StickerWidget", provider: ShelfProvider()) { StickerWidgetView(stickers: $0.stickers) }
            .configurationDisplayName("내 스티커")
            .description("모은 스티커를 홈 화면에 걸어 둬요.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}
