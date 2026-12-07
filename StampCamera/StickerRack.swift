//
//  StickerRack.swift
//  StampCamera
//
//  새 수집함 목록의 조각들: 문구점 걸이에 걸린 스티커 묶음.
//  설정 ▸ 앞으로 만들 기능의 '새 디자인' 스위치(design.new)가 켜졌을 때만 `CollectionView` 가 쓴다.
//  그림자 · 기울임 · 입체 꾸밈은 두지 않는다.
//

import SwiftUI

/// 걸이 묶음의 색. 종이와 받침은 실물 스티커 대지의 색이라 모양(라이트 · 다크)을 따르지 않는다.
enum RackPalette {
    /// 주황 머리띠: 지금 찍으면 여기에 모인다. 앱 아이콘의 주황.
    static let band = Color("RackBand")
    /// 머리띠 위 글자. 주황 위 6.0:1(고대비 7.4:1), 종이 위 14:1.
    static let ink = Color("RackInk")
    /// 어두운 바탕 위의 흐린 글자와 점선.
    static let muted = Color("RackMuted")
    static let paper = Color(hex: 0xFBF8F2)
    static let backing = Color(hex: 0xE9E4DA)
    static let perforation = Color(hex: 0xCFC8BC)
    /// 수집함 목록의 바탕. 걸이 구멍은 이 색으로 뚫려 보인다.
    static let wall = Color(hex: 0x141210)
}

/// 수집함 하나: 걸이 구멍이 뚫린 머리띠 + 그 아래 흰 테두리로 오려 낸 앞의 여섯 장.
struct StickerPackCard: View {
    let name: String
    let count: Int
    /// 지금 찍으면 여기에 모이는 묶음인가 (주황 머리띠).
    let active: Bool
    let stickers: [UIImage]

    @ScaledMetric(relativeTo: .body) private var cell: CGFloat = 44

    var body: some View {
        VStack(spacing: 0) {
            header
            if !active {
                Line()
                    .stroke(RackPalette.perforation, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .frame(height: 1)
            }
            sheet
        }
        .background(RackPalette.backing)
        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: name))
        .accessibilityValue(subtitle)
        .accessibilityAddTraits(.isButton)
    }

    private var subtitle: Text {
        active ? Text("여기에 담는 중") + Text(verbatim: " · ") + Text("\(count)장") : Text("\(count)장")
    }

    private var header: some View {
        VStack(spacing: 4) {
            Capsule()
                .fill(RackPalette.wall)
                .frame(width: 30, height: 8)
                .padding(.bottom, 3)
            Text(verbatim: name)
                .scaledFont(15, weight: .bold, design: .rounded)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            subtitle
                .scaledFont(12, weight: .medium, design: .rounded)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .foregroundStyle(RackPalette.ink)
        .padding(.horizontal, 8)
        .padding(.top, 9).padding(.bottom, 10)
        .frame(maxWidth: .infinity)
        .background(active ? RackPalette.band : RackPalette.paper)
    }

    /// 앞의 여섯 장을 세 칸 두 줄로. 적게 든 묶음도 같은 높이를 지켜 줄이 맞는다.
    private var sheet: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 8) {
            ForEach(Array(stickers.prefix(6).enumerated()), id: \.offset) { _, image in
                OutlinedSticker(image: image)
                    .frame(height: cell)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 12)
        .frame(height: cell * 2 + 8 + 24, alignment: .top)
    }
}

/// 흰 테두리로 오려 낸 스티커. 그림자가 아니라 같은 모양의 흰 종이를 여덟 방향으로 깔아 만든다.
private struct OutlinedSticker: View {
    let image: UIImage
    private static let offsets: [CGSize] = [(-1, 0), (1, 0), (0, -1), (0, 1), (-0.7, -0.7), (0.7, -0.7), (-0.7, 0.7), (0.7, 0.7)]
        .map { CGSize(width: $0.0 * 2, height: $0.1 * 2) }

    var body: some View {
        ZStack {
            ForEach(Array(Self.offsets.enumerated()), id: \.offset) { _, offset in
                Image(uiImage: image)
                    .renderingMode(.template)
                    .resizable().scaledToFit()
                    .foregroundStyle(.white)
                    .offset(offset)
            }
            Image(uiImage: image)
                .resizable().scaledToFit()
        }
        .padding(2)
    }
}

/// 마지막 칸: 점선으로 그린 빈 묶음. 누르면 새 수집함을 만든다.
/// 보이지 않는 묶음 한 장을 깔아 옆 묶음과 크기가 늘 같다.
struct NewPackCell: View {
    var body: some View {
        StickerPackCard(name: " ", count: 0, active: false, stickers: [])
            .hidden()
            .accessibilityHidden(true)
            .overlay {
                Label("새 수집함", systemImage: "plus")
                    .scaledFont(14, weight: .semibold, design: .rounded)
                    .foregroundStyle(RackPalette.muted)
                    .multilineTextAlignment(.center)
                    .padding(8)
            }
            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous)
                .strokeBorder(RackPalette.muted, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
            .contentShape(Rectangle())
    }
}

/// 돋보기를 누르면 목록 위에 펴지는 찾기 칸.
struct RackSearchField: View {
    @Binding var text: String
    var focused: FocusState<Bool>.Binding

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(RackPalette.muted)
                .accessibilityHidden(true)
            TextField("", text: $text, prompt: Text("한 마디, 장소, 날짜로 찾기").foregroundStyle(RackPalette.muted))
                .focused(focused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .foregroundStyle(.white)
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(RackPalette.muted)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("지우기")
            }
        }
        .scaledFont(16)
        .padding(.horizontal, 12).padding(.vertical, 10)
        .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous)
            .strokeBorder(RackPalette.muted, lineWidth: 1))
    }
}

/// 아래에 붙는 "지도에서 보기" 단추의 모양: 흰 선 테두리.
struct RackOutlineButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaledFont(16, weight: .bold, design: .rounded)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(RackPalette.wall)
            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous)
                .strokeBorder(.white, lineWidth: 1.5))
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(Rectangle())
    }
}

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.midY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return p
    }
}
