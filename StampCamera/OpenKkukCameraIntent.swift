//
//  OpenKkukCameraIntent.swift
//  StampCamera  (shared with the KkukControls widget extension)
//
//  The App Intent behind the Control Center / Lock Screen control. Running it
//  foregrounds the app and routes straight to the live camera.
//
//  ⚠️ Target membership: add this file to BOTH the StampCamera app target and
//  the KkukControls widget-extension target (File Inspector ▸ Target Membership)
//  so the control can reference the intent and the app can run it.
//

import AppIntents
import CoreSpotlight
import CoreTransferable
import UIKit
import UniformTypeIdentifiers

struct OpenKkukCameraIntent: AppIntent {
    static let title: LocalizedStringResource = "펀칭 카메라 열기"
    static let description = IntentDescription("펀칭 카메라를 바로 엽니다.")

    // Foreground the app when the control is tapped; `perform()` then runs in
    // the app process, where the router lives.
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        CameraLaunchRouter.shared.requestCamera()
        return .result()
    }
}

/// Surfaces "펀칭 카메라 열기" as a system App Shortcut. This alone lets the user
/// add a camera button to Control Center and the Lock Screen via the Shortcuts
/// app today — the dedicated ControlWidget (KkukControls) is the polished
/// one-tap version on top of the same intent.
struct KkukAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenKkukCameraIntent(),
            phrases: [
                "\(.applicationName) 카메라 켜 줘",
                "\(.applicationName) 열기",
                "\(.applicationName)으로 사진 찍기"
            ],
            shortTitle: "카메라 열기",
            systemImageName: "camera.fill"
        )
        AppShortcut(
            intent: CopyLatestStickerIntent(),
            phrases: [
                "\(.applicationName)에서 최근 스티커 복사해 줘",
                "\(.applicationName) 마지막 스티커 복사해줘",
                "\(.applicationName) 최근 스티커"
            ],
            shortTitle: "최근 스티커",
            systemImageName: "doc.on.doc"
        )
        AppShortcut(
            intent: FindStickersIntent(),
            phrases: [
                "\(.applicationName)에서 내 스티커 찾을래",
                "\(.applicationName)에서 스티커 찾아줘"
            ],
            shortTitle: "스티커 찾기",
            systemImageName: "magnifyingglass"
        )
        AppShortcut(
            intent: OpenStampIntent(),
            phrases: [
                "\(.applicationName)에서 \(\.$target) 보여 줘",
                "\(.applicationName)에서 \(\.$target) 열어줘"
            ],
            shortTitle: "스티커 열기",
            systemImageName: "seal"
        )
    }
}

// MARK: - 스티커 (Siri · Spotlight)
//
// 수집함에 모은 스티커를 Siri · Spotlight 가 찾게 한다. 글귀 · 수집함 이름 · 장소로 찾고,
// 누르면 그 스티커가 열린다. 인텐트는 화면 없이도 돌기 때문에 CollectionStore 를 거치지 않고
// Documents/Collection 의 곁 파일(.txt 글귀 · .grp 수집함 · .json 때와 곳)만 바로 읽는다(그림은 읽지 않는다).
// 색인(IndexedEntity)은 iOS 18 부터라 그 부분만 나눠 둔다.

struct StampEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource("스티커", comment: "Siri/Spotlight: one collected sticker")
    )
    static let defaultQuery = StampQuery()

    let id: String
    let caption: String
    let album: String
    let place: String
    let createdAt: Date
    let imageURL: URL

    var displayRepresentation: DisplayRepresentation {
        let title = caption.isEmpty ? createdAt.formatted(date: .abbreviated, time: .omitted) : caption
        let subtitle = [album, place].filter { !$0.isEmpty }.joined(separator: " · ")
        return DisplayRepresentation(title: "\(title)", subtitle: "\(subtitle)", image: .init(url: imageURL))
    }
}

/// 단축어에서 다음 동작으로 넘기면 스티커 그림(PNG)이, 글을 받는 동작이면 적어 둔 글귀가 간다.
extension StampEntity: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .png) { SentTransferredFile($0.imageURL) }
        ProxyRepresentation(exporting: \.caption)
    }
}

@available(iOS 18.0, *)
extension StampEntity: IndexedEntity {
    var attributeSet: CSSearchableItemAttributeSet {
        let set = defaultAttributeSet
        set.textContent = [caption, album, place].filter { !$0.isEmpty }.joined(separator: "\n")
        set.thumbnailURL = imageURL
        set.contentCreationDate = createdAt
        return set
    }
}

struct StampQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [StampEntity] {
        let wanted = Set(identifiers)
        return StampLibrary.all().filter { wanted.contains($0.id) }
    }

    /// 글귀 · 수집함 이름 · 장소에서 찾는다(대소문자 · 악센트 무시).
    func entities(matching string: String) async throws -> [StampEntity] {
        let query = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return [] }
        func matches(_ s: String) -> Bool { s.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
        return StampLibrary.all().filter { matches($0.caption) || matches($0.album) || matches($0.place) }
    }

    /// 가장 최근에 뜯은 스티커부터.
    func suggestedEntities() async throws -> [StampEntity] {
        Array(StampLibrary.all().reversed().prefix(20))
    }
}

/// 스티커를 연다. Spotlight · Siri 결과를 누르면 여기로 온다.
struct OpenStampIntent: OpenIntent {
    static let title = LocalizedStringResource("스티커 열기", comment: "Siri/Spotlight: open a collected sticker")
    static let description = IntentDescription(
        LocalizedStringResource("수집함에 모은 스티커 하나를 열어 봅니다.", comment: "Siri: open sticker description")
    )

    @Parameter(title: LocalizedStringResource("스티커", comment: "Siri/Spotlight: one collected sticker"),
               description: LocalizedStringResource("열어 볼 스티커", comment: "Siri: sticker parameter description"))
    var target: StampEntity

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        CameraLaunchRouter.shared.stampRequest = target.id
        return .result()
    }
}

enum StampLibrary {
    static var directory: URL {
        (FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory)
            .appendingPathComponent("Collection", isDirectory: true)
    }

    /// CollectionStore 가 쓰는 곁 파일의 때와 곳만 읽는다.
    private struct Meta: Decodable {
        var createdAt: Date
        var place: String?
    }

    /// 수집함의 스티커들, 뜯은 순서대로. 스티커 하나는 "<ms>.png" (움직이는 ".live.png" 는 곁 파일).
    static func all() -> [StampEntity] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        return urls
            .filter { $0.pathExtension == "png" && !$0.lastPathComponent.hasSuffix(".live.png") }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .map { url in
                func text(_ ext: String) -> String {
                    ((try? String(contentsOf: url.appendingPathExtension(ext), encoding: .utf8)) ?? "")
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                }
                let meta = (try? Data(contentsOf: url.appendingPathExtension("json")))
                    .flatMap { try? JSONDecoder().decode(Meta.self, from: $0) }
                let ms = Double(url.deletingPathExtension().lastPathComponent) ?? 0
                return StampEntity(
                    id: url.lastPathComponent,
                    caption: text("txt"),
                    album: text("grp"),
                    place: meta?.place ?? "",
                    createdAt: meta?.createdAt ?? Date(timeIntervalSince1970: ms / 1000),
                    imageURL: url
                )
            }
    }

    /// 앱을 열 때와 뒤로 보낼 때 부른다. 지운 스티커가 남지 않게 통째로 다시 싣는다.
    static func reindex() async {
        // "펀칭에서 <스티커> 열어줘" 의 스티커 이름을 Siri 가 새로 알게 한다.
        KkukAppShortcuts.updateAppShortcutParameters()
        guard #available(iOS 18.0, *) else { return }
        let index = CSSearchableIndex.default()
        try? await index.deleteAppEntities(ofType: StampEntity.self)
        try? await index.indexAppEntities(all())
    }
}

// MARK: - 최근 스티커 · 스티커 찾기 · 카메라 자리
//
// "펀칭 마지막 스티커 복사해줘" — 앱을 열지 않고 가장 최근 스티커를 복사하고 그림(PNG 파일)으로 돌려준다.
// "펀칭에서 스티커 찾아줘" — 글귀 · 수집함 · 장소로 찾아 스티커 목록으로 돌려준다.
// 뜯기 · 담기 · 복사 · 보내기는 무료 칸이라 잠그지 않는다(StampCameraPlans.swift).

enum StampIntentError: Error, CustomLocalizedStringResourceConvertible {
    case noSticker

    var localizedStringResource: LocalizedStringResource {
        LocalizedStringResource("아직 뜯은 스티커가 없어요.", comment: "Siri: no sticker collected yet")
    }
}

/// 가장 최근 스티커를 복사하고 돌려준다. 움직이는 스티커도 멈춘 그림(PNG)으로 간다.
struct CopyLatestStickerIntent: AppIntent {
    static let title = LocalizedStringResource("최근 스티커 복사", comment: "Siri: copy the most recent sticker")
    static let description = IntentDescription(
        LocalizedStringResource("가장 최근에 뜯은 스티커를 복사하고 다음 동작에 그림으로 넘깁니다.", comment: "Siri: copy latest sticker description")
    )

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> & ProvidesDialog {
        guard let latest = StampLibrary.all().last,
              let data = try? Data(contentsOf: latest.imageURL) else { throw StampIntentError.noSticker }
        UIPasteboard.general.setData(data, forPasteboardType: UTType.png.identifier)
        let file = IntentFile(data: data, filename: latest.imageURL.lastPathComponent, type: .png)
        return .result(value: file, dialog: IntentDialog(LocalizedStringResource(
            "가장 최근 스티커를 복사했어요. 붙여 넣으면 돼요.", comment: "Siri: latest sticker copied")))
    }
}

/// 글귀 · 수집함 이름 · 장소로 스티커를 찾는다.
struct FindStickersIntent: AppIntent {
    static let title = LocalizedStringResource("스티커 찾기", comment: "Siri: find stickers by a word")
    static let description = IntentDescription(
        LocalizedStringResource("적어 둔 글귀, 수집함 이름, 장소에서 스티커를 찾습니다.", comment: "Siri: find stickers description")
    )

    @Parameter(title: LocalizedStringResource("찾을 말", comment: "Siri: search word parameter"),
               requestValueDialog: IntentDialog(LocalizedStringResource("어떤 말로 찾을까요?", comment: "Siri: ask what to search")))
    var query: String

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$query) 스티커 찾기")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<[StampEntity]> & ProvidesDialog {
        let found = Array(try await StampQuery().entities(matching: query).reversed())   // 최근 것부터
        let dialog = found.isEmpty
            ? IntentDialog(LocalizedStringResource("‘\(query)’ 스티커가 없어요.", comment: "Siri: no sticker found. Argument is the search word"))
            : IntentDialog(LocalizedStringResource("‘\(query)’ 스티커: \(found.count)장.", comment: "Siri: stickers found. Arguments: search word, count"))
        return .result(value: found, dialog: dialog)
    }
}

/// 시스템이 '카메라 앱' 으로 부르는 자리(동작 버튼 · 카메라 컨트롤)에 펀칭 카메라를 알린다.
/// 단축어 목록에는 '펀칭 카메라 열기' 하나만 보이게 숨긴다.
/// Apple 의 카메라 스키마(.camera.startCapture)는 촬영 모드 · 렌즈를 받아야 해서 맞지 않아 쓰지 않는다.
struct StartPunchCaptureIntent: CameraCaptureIntent {
    static let title = LocalizedStringResource("펀칭 카메라 열기", comment: "Siri: open the punching camera")
    static let isDiscoverable = false

    @MainActor
    func perform() async throws -> some IntentResult {
        CameraLaunchRouter.shared.requestCamera()
        return .result()
    }
}
