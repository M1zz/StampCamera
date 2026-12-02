//
//  OnboardingView.swift
//  StampCamera
//
//  처음 연 사람에게 세 단계:
//    1. 샘플 사진의 강아지를 눌러 진짜로 스티커를 뜯어 본다 (찍은 사진과 같은 PhotoShot · 오려내기 코드).
//    2. 뜯은 그 스티커가 메시지에 붙는 모습.
//    3. 내 순간으로 시작 — [카메라로 시작] 뒤에 앱이 카메라를 묻고, [사진에서 고르기] 는 권한 없이 사진을 고른다.
//  샘플로 뜯은 스티커는 저장하지 않는다. 띄우고 닫는 일은 ContentView 가 한다(hasSeenOnboarding).
//

import SwiftUI
import PhotosUI
import LeeoKit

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
                Button("다음") { go(2) }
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

    private var messageStep: some View {
        VStack(spacing: 22) {
            heading("메시지에 바로 붙여요",
                    "뜯은 스티커는 수집함에 모이고, 메시지에서 바로 꺼내 붙일 수 있어요.")

            VStack(spacing: 10) {
                HStack {
                    Text("산책 갈까?")
                        .font(.body)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color.white.opacity(0.16)))
                    Spacer(minLength: 60)
                }
                HStack {
                    Spacer(minLength: 60)
                    if let sticker {
                        Image(uiImage: sticker)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: 150, maxHeight: 170)
                            .rotationEffect(.degrees(reduceMotion ? 0 : 6))
                            .shadow(color: .black.opacity(0.4), radius: 8, y: 4)
                            .accessibilityLabel("강아지 스티커")
                    }
                }
            }
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.black.opacity(0.45)))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(.white.opacity(0.08)))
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
