//
//  StampCameraSupportView.swift
//  StampCamera
//
//  앱의 하나뿐인 설정 화면 — 카메라 오른쪽 위 톱니에서 연다.
//  구역은 앱의 세 칸(뜯기 · 보기 · 쓰기)과 지원 순서다 (IDENTITY.md §3).
//

import SwiftUI
import StoreKit
import LeeoKit
import UniformTypeIdentifiers

struct StampCameraSupportView: View {
    @ObservedObject var collection: CollectionStore
    @Environment(\.dismiss) private var dismiss

    // 보관: 스티커를 파일로 꺼내기 · 파일에서 가져오기
    @State private var sharePayload: SharePayload?
    @State private var makingBackup = false
    @State private var pickBackup = false
    @State private var importResult: StickerImportResult?
    @State private var importError: String?

    /// 모아둔 움직이는 스티커를 화면 곳곳에서 재생할지 (LiveArt 가 읽는 값)
    @AppStorage("liveAutoPlay") private var liveAutoPlay = true
    /// 꺼짐 = 점 인디케이터, 켜짐 = 책처럼 종이 넘기기
    @AppStorage("pageCurl") private var pageCurl = false

    @State private var showPrintGuide = false
    @ObservedObject private var plans = PunchingPlans.shared
    @State private var showPaywall = false
    @State private var showGraduation = false
    @State private var managingSubscription = false
    /// 복원했는데 찾은 것이 없을 때 그대로 말한다. 조용히 끝나면 단추가 고장 난 줄 안다.
    @State private var restoreMessage: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    // 산 사람은 눌러서 내 회원 카드로 들어간다
                    LeeoPlanLink<StampCameraSpec>(plans.tier.plan) {
                        HStack {
                            Label("지금 쓰는 칸", systemImage: "seal")
                            Spacer()
                            Text(plans.tier.title).foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                    } plans: {
                        PaywallView()
                    }
                    if plans.tier < .pro {
                        Button {
                            showPaywall = true
                        } label: {
                            Label("Plus · Pro 보기", systemImage: "sparkles")
                        }
                    }
                    // 구독 중일 때만. 구독을 관리하는 자리 바로 아래에 평생으로 옮겨 가는 길을 늘 둔다.
                    if plans.subscription != nil {
                        Button {
                            managingSubscription = true
                        } label: {
                            Label("구독 관리", systemImage: "creditcard")
                        }
                        Button {
                            showGraduation = true
                        } label: {
                            Label(LeeoLadderText.switchToLifetimeEntry, systemImage: "infinity")
                        }
                    }
                    // 개발자 응원하기: 판매 중인 팁이 있어야 선다.
                    LeeoTipJarLink<StampCameraSpec>(tipJar: StampCameraSpec.tipJar)
                    if let first = PunchingPlans.shared.store.gifts.first, let last = PunchingPlans.shared.store.gifts.last {
                        GiftLink(first: first, last: last, gifts: PunchingPlans.shared.store.gifts)
                    }
                    Button {
                        Task {
                            await plans.restore()
                            if plans.tier == .free {
                                restoreMessage = plans.store.lastError
                                    ?? String(localized: "이 Apple 계정에서 구매한 기록을 찾지 못했어요.")
                            }
                        }
                    } label: {
                        Label("구매 복원", systemImage: "arrow.clockwise")
                    }
                    .disabled(plans.isWorking)
                    // 구독을 파는 자리에는 약관 · 개인정보 링크가 함께 있어야 한다 (심사 3.1.2(c)).
                    SubscriptionLegalLinks(style: .rows)
                } header: {
                    Text(LeeoTipText.planSection)
                } footer: {
                    Text("뜯기, 담기, 메시지와 키보드로 보내기는 언제나 무료예요. 응원하기는 기능을 열지 않아요.")
                }

                Section {
                    Toggle("움직임 자동 재생", isOn: $liveAutoPlay)
                    Toggle("책처럼 넘기기", isOn: $pageCurl)
                } header: {
                    Text("보기")
                } footer: {
                    Text("자동 재생을 끄면 어디서나 멈춘 모습으로 보여요. 움직임은 지워지지 않아요.")
                }

                Section {
                    NavigationLink {
                        StickerUseGuide()
                    } label: {
                        Label("메시지·키보드에서 쓰기", systemImage: "message")
                    }
                    Button {
                        showPrintGuide = true
                    } label: {
                        Label("종이 스티커로 인쇄하기", systemImage: "printer")
                    }
                } header: {
                    Text("쓰기")
                }

                keepSection

                Section {
                    LeeoSupportSection<StampCameraSpec>()
                    NavigationLink(LeeoRoadmapText.entry) { RoadmapScreen() }
                    LeeoShareAppLink<StampCameraSpec>()
                } header: {
                    Text("지원")
                }
            }
            .leeoDepth(showPrintGuide || showPaywall || showGraduation)   // 피사계 심도: 뜬 시트가 앞
            .navigationTitle("설정")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("완료", systemImage: "checkmark") { dismiss() }
                }
            }
            .sheet(isPresented: $showPrintGuide) {
                PrintGuideView()
            }
            .sheet(isPresented: $showPaywall) {
                PaywallView()
            }
            .sheet(isPresented: $showGraduation) {
                LeeoGraduationOfferView(graduate: plans.product(PlanProducts.graduate)) {
                    await plans.refresh()
                }
                .subscriptionLegalBar()
                .presentationDragIndicator(.visible)
            }
            .manageSubscriptionsSheet(isPresented: $managingSubscription)
            .alert("구매 복원", isPresented: Binding(get: { restoreMessage != nil },
                                                 set: { if !$0 { restoreMessage = nil } })) {
                Button("확인", role: .cancel) { }
            } message: {
                Text(restoreMessage ?? "")
            }
            .task { await plans.refresh() }
            #if DEBUG
            // -ScreenshotScene paywall: 설정을 잠깐 보인 뒤 요금제를 연다 (심사용 화면 녹화)
            .task {
                guard ScreenshotScene.scene == "paywall" else { return }
                try? await Task.sleep(for: .seconds(2))
                showPaywall = true
            }
            #endif
            .sheet(item: $sharePayload) { payload in
                ShareSheet(items: payload.items)
            }
            .fileImporter(isPresented: $pickBackup, allowedContentTypes: [.punchingStickers]) { result in
                switch result {
                case .success(let url):
                    collection.importArchive(at: url) { outcome in
                        switch outcome {
                        case .success(let r): importResult = r
                        case .failure(let e): importError = e.localizedDescription
                        }
                    }
                case .failure(let e):
                    importError = e.localizedDescription
                }
            }
            .alert(item: $importResult) { r in
                Alert(title: Text(StickerImportResult.title(r)),
                      message: Text(StickerImportResult.message(r)))
            }
            .alert("가져오지 못했어요", isPresented: Binding(
                get: { importError != nil }, set: { if !$0 { importError = nil } })) {
                Button("확인", role: .cancel) { }
            } message: {
                Text(importError ?? "")
            }
        }
    }

    /// 보관 — 스티커는 이 기기 안에 원본 그대로 있고, 언제든 파일로 꺼내 둘 수 있다.
    private var keepSection: some View {
        Section {
            Button {
                makingBackup = true
                collection.makeArchive(album: nil) { url in
                    makingBackup = false
                    if let url { sharePayload = SharePayload(items: [url]) }
                }
            } label: {
                HStack {
                    Label("스티커를 파일로 꺼내기", systemImage: "archivebox")
                    Spacer()
                    LeeoPhaseIcon(makingBackup ? .loading : .idle)
                }
            }
            .disabled(makingBackup || collection.stamps.isEmpty)

            Button { pickBackup = true } label: {
                Label("파일에서 가져오기", systemImage: "square.and.arrow.down")
            }
        } header: {
            Text("보관")
        } footer: {
            Text("모은 스티커를 원본 사진과 함께 파일 하나로 꺼내 둘 수 있어요. 가져오기는 더하기만 하고 지금 있는 스티커는 지우지 않아요.")
        }
    }
}

extension StickerImportResult {
    static func title(_ r: StickerImportResult) -> String {
        r.added > 0 ? String(localized: "스티커 \(r.added)장을 받았어요")
                    : String(localized: "새로 받은 스티커가 없어요")
    }
    static func message(_ r: StickerImportResult) -> String {
        var parts: [String] = []
        if !r.albums.isEmpty {
            parts.append(String(localized: "수집함: \(r.albums.joined(separator: ", "))"))
        }
        if r.skipped > 0 {
            parts.append(String(localized: "이미 있는 \(r.skipped)장은 건너뛰었어요."))
        }
        return parts.joined(separator: "\n")
    }
}

/// 설정 ▸ 쓰기 ▸ 메시지·키보드에서 쓰기 — 뜯은 스티커를 다른 앱에서 꺼내는 두 길.
private struct StickerUseGuide: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        List {
            Section {
                step(1, "메시지 앱에서 대화를 열어요.")
                step(2, "입력창 옆 ＋ 단추를 누르고 ‘스티커’에서 펀칭 스티커를 골라요.")
                step(3, "꾹 눌러 대화 위 아무 데나 붙여요. 움직이는 스티커는 움직이며 붙어요.")
            } header: {
                Text("메시지")
            } footer: {
                Text("수집함마다 스티커 묶음이 따로 나와요.")
            }

            Section {
                step(1, "아래 ‘설정 열기’ ▸ 키보드 ▸ 펀칭 스티커를 켜요.")
                step(2, "같은 곳에서 ‘전체 접근 허용’도 켜요. 스티커를 복사해 붙이는 데 필요해요.")
                step(3, "아무 앱에서나 키보드의 지구본 단추를 눌러 펀칭 스티커로 바꿔요.")
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                } label: {
                    Label("설정 열기", systemImage: "gear")
                }
            } header: {
                Text("키보드")
            } footer: {
                Text("스티커는 기기 안에서만 오가요. 키보드는 입력한 글자를 읽거나 보내지 않아요.")
            }
        }
        .navigationTitle("메시지·키보드에서 쓰기")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func step(_ n: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(n)")
                .font(.system(.body, design: .rounded, weight: .bold))
                .foregroundStyle(.secondary)
            Text(text)
        }
    }
}

// MARK: - 선물하기

/// 설정 ▸ 선물하기. 들어가면 칸 · 기간(Plus · Pro 1개월 · 1년)을 고르고 선물하는 한 화면이다(LeeoKit `LeeoGiftPickerView`).
/// ⚠️ 상품이 App Store 에서 와야 줄이 선다(`isAvailable`). 이미 보냈거나 결제만 되고 코드를 못 받은 선물이 있으면 늘 선다.
/// ⚠️ 선물 엔진은 따로 지켜본다 — 상품은 앱이 뜬 뒤에 온다. 적힌 순서대로 불러오므로 마지막이 오면 다 온 것이다.
/// ⚠️ 선물 화면 문구는 LeeoKit 카탈로그(`LeeoGiftText`)에 있다. 설정 줄 "선물하기" 만 앱 카탈로그에 있다.
private struct GiftLink: View {
    @ObservedObject var first: LeeoGiftStore
    @ObservedObject var last: LeeoGiftStore
    let gifts: [LeeoGiftStore]
    @State private var showSupport = false

    private var senders: [LeeoGiftStore] {
        gifts.filter { $0.isAvailable || $0.pendingCount > 0 || !$0.sentGifts.isEmpty }
    }

    var body: some View {
        let senders = self.senders
        if !senders.isEmpty {
            NavigationLink {
                LeeoGiftPickerView<StampCameraSpec>(gifts: senders, showsRedeemLink: false,
                                                    onContactSupport: { showSupport = true })
                    .sheet(isPresented: $showSupport) {
                        NavigationStack {
                            LeeoFeedbackView<StampCameraSpec>(initialType: .bug,
                                                              extraInfo: gifts.flatMap(\.supportLines),
                                                              initialCategory: .purchase)
                        }
                    }
            } label: {
                Label("선물하기", systemImage: "gift")
            }
        }
    }
}
