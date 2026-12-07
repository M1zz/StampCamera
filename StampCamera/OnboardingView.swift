//
//  OnboardingView.swift
//  StampCamera
//
//  처음 연 사람에게 세 단계:
//    1. 샘플 사진의 강아지를 눌러 진짜로 스티커를 뜯어 본다 (찍은 사진과 같은 PhotoShot · 오려내기 코드).
//    2. 뜯은 그 스티커를 메시지 대화로 직접 보내 본다 — 서랍에서 눌러 입력 칸에 올리고, 파란 화살표로 보낸다.
//       화면 · 순서 · 보내는 소리가 진짜 메시지 앱과 같다.
//    3. 내 순간으로 시작 — [카메라로 시작] 뒤에 앱이 카메라를 묻고, [사진에서 고르기] 는 권한 없이 사진을 고른다.
//  샘플로 뜯은 스티커는 저장하지 않는다. 띄우고 닫는 일은 ContentView 가 한다(hasSeenOnboarding).
//

import SwiftUI
import PhotosUI
import LeeoKit
import AudioToolbox

struct OnboardingView: View {
    /// 끝까지 왔다. 사진을 골랐으면 그 사진, 카메라로 시작하면 nil.
    let onFinish: (UIImage?) -> Void
    let onSkip: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = 0
    @State private var shot: PhotoShot?
    @State private var candidates: [StickerCandidate] = []
    /// 샘플에서 뜯은 스티커 — 둘째 단계의 메시지에도 그대로 붙는다.
    @State private var sticker: UIImage?
    @State private var cutting = false
    /// 둘째 단계: 스티커를 입력 칸에 올렸는가 → 보냈는가
    @State private var staged = false
    @State private var stuck = false
    @State private var hintPulse = false
    @State private var photoItem: PhotosPickerItem?

    private static let sample = UIImage(named: "OnboardingSample")
    private let accent = Color(hex: 0xE8504E)
    private let lastStep = 2

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView {
                Group {
                    switch step {
                    case 0: punchStep
                    case 1: messageStep
                    default: startStep
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
                .transition(reduceMotion ? .opacity : .asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)))
                .id(step)
            }
            .scrollBounceBehavior(.basedOnSize)
            bottomBar
        }
        .background(Color(hex: 0x141210).ignoresSafeArea())
        .preferredColorScheme(.dark)
        .task { prepare() }
        .onChange(of: photoItem) { _, item in loadPhoto(item) }
    }

    // MARK: - 위 · 아래

    private var topBar: some View {
        HStack {
            HStack(spacing: 6) {
                ForEach(0...lastStep, id: \.self) { i in
                    Capsule()
                        .fill(i == step ? accent : .white.opacity(0.25))
                        .frame(width: i == step ? 18 : 6, height: 6)
                }
            }
            .accessibilityHidden(true)
            Spacer()
            if step < lastStep {
                Button("건너뛰기") { skip() }
                    .scaledFont(15, weight: .semibold, design: .rounded)
                    .foregroundStyle(.white.opacity(0.7))
            }
        }
        .frame(minHeight: 44)
        .padding(.horizontal, 24)
    }

    @ViewBuilder private var bottomBar: some View {
        VStack(spacing: 12) {
            switch step {
            case 0:
                Button(sticker == nil ? "뜯어 보기" : "다음") {
                    if sticker == nil { punch(at: nil) } else { go(1) }
                }
                .buttonStyle(OnboardingPrimary(accent: accent))
                .disabled(cutting)
            case 1:
                Button(stuck ? "다음" : (staged ? "보내기" : "붙여 보기")) {
                    if stuck { go(2) } else { stick() }
                }
                .buttonStyle(OnboardingPrimary(accent: accent))
            default:
                Button { finish(nil) } label: {
                    Label("카메라로 시작", systemImage: "camera.fill")
                }
                .buttonStyle(OnboardingPrimary(accent: accent))
                PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                    Text("사진에서 고르기")
                        .scaledFont(15, weight: .semibold, design: .rounded)
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .frame(maxWidth: 520)
    }

    // MARK: - 1. 직접 뜯어 보기

    private var punchStep: some View {
        VStack(spacing: 18) {
            heading("사진에서 스티커를 뜯어 볼까요?",
                    sticker == nil ? "강아지를 톡 눌러 보세요." : "뜯었어요! 배경은 알아서 떼어져요.")

            if let photo = Self.sample {
                ZStack {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .opacity(sticker == nil ? 1 : 0.25)
                        .overlay {
                            GeometryReader { g in
                                Color.clear
                                    .contentShape(Rectangle())
                                    .onTapGesture { p in
                                        punch(at: CGPoint(x: p.x / g.size.width, y: p.y / g.size.height))
                                    }
                            }
                        }
                        .overlay(alignment: .center) {
                            if sticker == nil {
                                Image(systemName: cutting ? "scissors" : "hand.tap.fill")
                                    .font(.system(size: 34, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .padding(16)
                                    .background(Circle().fill(.black.opacity(0.35)))
                                    .scaleEffect(hintPulse ? 1.12 : 0.94)
                                    .allowsHitTesting(false)
                                    .offset(y: -20)
                            }
                        }

                    if let sticker {
                        Image(uiImage: sticker)
                            .resizable()
                            .scaledToFit()
                            .padding(18)
                            .shadow(color: .black.opacity(0.5), radius: 14, y: 8)
                            .rotationEffect(.degrees(reduceMotion ? 0 : -4))
                            .transition(reduceMotion ? .opacity : .scale(scale: 0.6).combined(with: .opacity))
                    }
                }
                .frame(maxHeight: 420)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(sticker == nil ? Text("강아지 사진") : Text("뜯은 강아지 스티커"))
                .accessibilityAddTraits(sticker == nil ? .isButton : .isImage)
                .accessibilityAction { if sticker == nil { punch(at: nil) } }
            }
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { hintPulse = true }
        }
    }

    // MARK: - 2. 메시지에 붙이기

    private static let bubbleBlue = Color(hex: 0x0A84FF)
    private static let bubbleGray = Color(hex: 0x262629)

    private var messageStep: some View {
        VStack(spacing: 18) {
            heading("메시지에 바로 붙여요",
                    stuck ? "붙였어요! 진짜 메시지에서는 + 를 눌러 이 앱을 고르면 돼요."
                          : (staged ? "파란 화살표를 눌러 보내세요."
                                    : "아래 스티커를 톡 눌러 대화에 붙여 보세요."))

            // 메시지 앱 그대로 — 대화 · 입력 칸 · 스티커 서랍
            VStack(spacing: 0) {
                // 받는 사람
                VStack(spacing: 4) {
                    Image(systemName: "pawprint.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(LinearGradient(colors: [Color(hex: 0xA5ABB8), Color(hex: 0x858994)],
                                                                 startPoint: .top, endPoint: .bottom)))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.06))
                .accessibilityHidden(true)

                // 대화
                VStack(spacing: 6) {
                    HStack {
                        Text("산책 갈까?")
                            .font(.body)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Self.bubbleGray, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        Spacer(minLength: 60)
                    }
                    HStack {
                        Spacer(minLength: 60)
                        VStack(alignment: .trailing, spacing: 2) {
                            if stuck, let sticker {
                                Image(uiImage: sticker)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 120, height: 120)
                                    .transition(reduceMotion ? .opacity
                                                : .move(edge: .bottom).combined(with: .scale(scale: 0.4, anchor: .bottomLeading)).combined(with: .opacity))
                                    .accessibilityLabel("강아지 스티커")
                                Text("전송됨")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(.white.opacity(0.55))
                                    .transition(.opacity)
                            }
                        }
                    }
                    .frame(height: 138, alignment: .top)
                }
                .padding(.horizontal, 14)
                .padding(.top, 12)

                // 입력 칸
                HStack(alignment: .bottom, spacing: 10) {
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.7))
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(Color.white.opacity(0.14)))
                        .accessibilityHidden(true)
                    HStack(alignment: .bottom, spacing: 6) {
                        if staged, !stuck, let sticker {
                            Image(uiImage: sticker)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 58, height: 58)
                                .padding(.vertical, 5)
                                .transition(reduceMotion ? .opacity : .scale(scale: 0.4).combined(with: .opacity))
                                .accessibilityHidden(true)
                        } else {
                            Text(verbatim: "iMessage")
                                .font(.body)
                                .foregroundStyle(.white.opacity(0.35))
                                .padding(.vertical, 6)
                                .accessibilityHidden(true)
                        }
                        Spacer(minLength: 0)
                        if staged, !stuck {
                            Button(action: send) {
                                Image(systemName: "arrow.up.circle.fill")
                                    .font(.system(size: 30))
                                    .symbolRenderingMode(.palette)
                                    .foregroundStyle(.white, Self.bubbleBlue)
                                    .scaleEffect(hintPulse ? 1.18 : 1)
                            }
                            .buttonStyle(.plain)
                            .padding(.bottom, 2)
                            .transition(.scale.combined(with: .opacity))
                            .accessibilityLabel("보내기")
                        }
                    }
                    .padding(.leading, 12)
                    .padding(.trailing, 3)
                    .frame(minHeight: 34)
                    .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .strokeBorder(.white.opacity(0.22)))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

                // 스티커 서랍
                HStack(spacing: 10) {
                    Button(action: stage) {
                        ZStack(alignment: .bottomTrailing) {
                            if let sticker {
                                Image(uiImage: sticker)
                                    .resizable()
                                    .scaledToFit()
                                    .padding(6)
                            }
                            if !staged {
                                Image(systemName: "hand.tap.fill")
                                    .font(.system(size: 20, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .padding(7)
                                    .background(Circle().fill(accent))
                                    .offset(x: 8, y: 8)
                                    .accessibilityHidden(true)
                            }
                        }
                        .frame(width: 80, height: 80)
                        .scaleEffect(!staged && hintPulse ? 1.1 : 1)
                    }
                    .buttonStyle(.plain)
                    .disabled(staged)
                    .accessibilityLabel("강아지 스티커")
                    .accessibilityHint("붙여 보기")
                    // 서랍의 빈 칸들
                    ForEach(0..<2, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color.white.opacity(0.07))
                            .frame(width: 80, height: 80)
                            .accessibilityHidden(true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
                .background(Color(hex: 0x1C1C1E))
            }
            .background(Color.black)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(.white.opacity(0.12)))
        }
        .onAppear {
            guard !reduceMotion, !hintPulse else { return }
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) { hintPulse = true }
        }
    }

    /// 아래 큰 단추 — 지금 할 차례의 일을 한다.
    private func stick() {
        if staged { send() } else { stage() }
    }

    /// 서랍의 스티커를 입력 칸에 올린다 (진짜 메시지에서 스티커를 눌렀을 때처럼).
    private func stage() {
        guard !staged, sticker != nil else { return }
        Haptics.tick()
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.35, dampingFraction: 0.7)) {
            staged = true
        }
    }

    /// 파란 화살표 — 대화로 날아가고 메시지의 보내는 소리가 난다.
    private func send() {
        guard staged, !stuck else { return }
        Haptics.plop()
        AudioServicesPlaySystemSound(1004)   // 메시지 보냄 소리
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.72)) {
            stuck = true
        }
    }

    // MARK: - 3. 내 순간으로 시작

    private var startStep: some View {
        VStack(spacing: 22) {
            Image(systemName: "camera.aperture")
                .font(.system(size: 60, weight: .regular))
                .foregroundStyle(accent)
                .padding(.top, 24)
                .accessibilityHidden(true)
            heading("이제 내 순간을 뜯어 보세요",
                    "셔터를 꾹 눌렀다 떼면 그 순간이 스티커가 돼요. 찍으려면 카메라를 허락해 주세요.")
        }
    }

    private func heading(_ title: LocalizedStringKey, _ body: LocalizedStringKey) -> some View {
        VStack(spacing: 10) {
            Text(title)
                .scaledFont(26, weight: .heavy, design: .rounded)
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)
            Text(body)
                .scaledFont(16, weight: .medium, design: .rounded)
                .foregroundStyle(.white.opacity(0.75))
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - 동작

    /// 샘플 사진에서 대상을 찾아 둔다 — 찍은 사진과 같은 길(PhotoShot → 후보).
    private func prepare() {
        guard shot == nil, let photo = Self.sample else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let made = PhotoShot.make(photo: photo)
            let found = made.map { StickerProposals.candidates(for: $0) } ?? []
            DispatchQueue.main.async {
                shot = made
                candidates = found
                if cutting { cutting = false; punch(at: nil) }   // 준비 전에 눌렀으면 이어서 뜯는다
            }
        }
    }

    /// 누른 자리의 대상을 실제 스티커처럼 오려낸다. 자리가 없으면 가장 큰 대상.
    private func punch(at point: CGPoint?) {
        guard sticker == nil, !cutting else { return }
        cutting = true
        guard let shot else { return }                    // 준비가 끝나면 prepare 가 이어 부른다
        let label = point.flatMap { shot.map?.label(near: $0) } ?? 0
        guard let pick = candidates.first(where: { label != 0 && $0.label == label }) ?? candidates.first else {
            cutting = false
            return
        }
        Haptics.tick()
        DispatchQueue.global(qos: .userInitiated).async {
            let cut = StickerProposals.thumb(for: pick, in: shot, maxSide: 700) ?? pick.thumb
            DispatchQueue.main.async {
                cutting = false
                Haptics.plop()
                withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.55)) {
                    sticker = cut
                }
            }
        }
    }

    private func go(_ next: Int) {
        Haptics.pageTurn()
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.85)) {
            step = next
        }
    }

    private func loadPhoto(_ item: PhotosPickerItem?) {
        guard let item else { return }
        Task {
            guard let data = try? await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else { return }
            await MainActor.run { finish(image) }
        }
    }

    private func finish(_ photo: UIImage?) {
        LeeoAnalyticsCenter.track(.custom(name: "onboarding_completed", parameters: [:]))
        onFinish(photo)
    }

    private func skip() {
        LeeoAnalyticsCenter.track(.custom(name: "onboarding_skipped", parameters: [:]))
        onSkip()
    }
}

/// 앱의 빨간 주 단추와 같은 모양 — 아래에 가로로 꽉 차게.
private struct OnboardingPrimary: ButtonStyle {
    let accent: Color
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaledFont(17, weight: .bold, design: .rounded)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(accent, in: Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}
