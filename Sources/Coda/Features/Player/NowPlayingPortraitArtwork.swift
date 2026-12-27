// SPDX-License-Identifier: GPL-3.0-only
// Adapted from youshen2/MeloX NowPlayingPortraitArtwork.swift at
// 09713edb847a0f0a3515a34f779cc630d4fe5985. See ThirdPartyNotices/MeloX.md.
import SwiftUI

#if os(iOS)
/// Portrait artwork backed by the already-loaded cover image.
struct NowPlayingPortraitArtwork: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let image: PlatformImage?
    let isArtworkPage: Bool
    let isPlaying: Bool
    var rippleTransition: RippleCoverTransition? = nil

    @State private var bounceScale: CGFloat = 1
    // Vinyl spin bookkeeping: accumulated seconds plus, while playing, the
    // date the current spin segment started, so pausing freezes the disc
    // instead of snapping it back to zero.
    @State private var spinElapsed: Double = 0
    @State private var spinStart: Date?

    var body: some View {
        artwork
        .scaleEffect(bounceScale)
        .shadow(color: .black.opacity(shadowOpacity), radius: shadowRadius, y: shadowOffset)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: isPlaying)
        .task(id: shouldBounce) { await animateBounce() }
        .onChange(of: reduceMotion) { reduced in
            if reduced { resetBounce() }
            updateSpin()
        }
        .onChange(of: isPlaying) { _ in updateSpin() }
        .onChange(of: isArtworkPage) { _ in updateSpin() }
        .onAppear { updateSpin() }
    }

    /// On the artwork page the cover sits at the left (~72% of the width)
    /// with a cream vinyl disc peeking out on the right; in the 72pt lyrics
    /// header the plain square cover is kept so it stays legible.
    @ViewBuilder
    private var artwork: some View {
        if isArtworkPage {
            GeometryReader { geometry in
                let side = min(geometry.size.width, geometry.size.height)
                let coverSide = side * 0.72
                ZStack(alignment: .topLeading) {
                    vinylDisc(diameter: side * 0.70)
                        .position(x: side * 0.65, y: side / 2)
                    cover
                        .frame(width: coverSide, height: coverSide)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .overlay(alignment: .bottom) { waveformBars(width: coverSide) }
                        .position(x: coverSide / 2, y: side / 2)
                }
                .frame(width: geometry.size.width, height: geometry.size.height)
            }
        } else {
            cover
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    /// The rectangle sets the bounds; the cover fills it from an overlay so
    /// non-square artwork is center-cropped instead of growing the view past
    /// the frame the parent assigned.
    private var cover: some View {
        Rectangle().fill(.white.opacity(0.06))
            .overlay {
                if let image {
                    Image(platformImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    Image(systemName: "music.note")
                        .font(.system(size: 48, weight: .light))
                        .foregroundStyle(.white.opacity(0.3))
                }
            }
            .overlay {
                if let rippleTransition {
                    RippleCoverTransitionView(transition: rippleTransition)
                        .allowsHitTesting(false)
                }
            }
    }

    private var isSpinning: Bool { isArtworkPage && isPlaying && !reduceMotion }

    private func updateSpin() {
        if isSpinning {
            if spinStart == nil { spinStart = Date() }
        } else if let start = spinStart {
            spinElapsed += Date().timeIntervalSince(start)
            spinStart = nil
        }
    }

    /// One revolution every 12 seconds: a slow decorative turn, not 33rpm.
    private func spinAngle(at date: Date) -> Angle {
        var seconds = spinElapsed
        if let start = spinStart { seconds += date.timeIntervalSince(start) }
        return .degrees(seconds / 12 * 360)
    }

    @ViewBuilder
    private func vinylDisc(diameter: CGFloat) -> some View {
        if isSpinning {
            TimelineView(.animation) { context in
                discFace(diameter: diameter)
                    .rotationEffect(spinAngle(at: context.date))
            }
        } else {
            discFace(diameter: diameter)
                .rotationEffect(spinAngle(at: Date()))
        }
    }

    private func discFace(diameter: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(red: 0.98, green: 0.96, blue: 0.92),
                                 Color(red: 0.90, green: 0.87, blue: 0.80)],
                        center: .center, startRadius: 0, endRadius: diameter / 2
                    )
                )
            // Concentric groove rings.
            ForEach(0..<7, id: \.self) { ring in
                Circle()
                    .stroke(Color.black.opacity(0.07), lineWidth: 1)
                    .frame(width: diameter * (0.52 + CGFloat(ring) * 0.07),
                           height: diameter * (0.52 + CGFloat(ring) * 0.07))
            }
            // Center label: a small round crop of the cover.
            Group {
                if let image {
                    Image(platformImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    Color.white.opacity(0.25)
                }
            }
            .frame(width: diameter * 0.34, height: diameter * 0.34)
            .clipShape(Circle())
            // Spindle hole.
            Circle()
                .fill(Color(red: 0.35, green: 0.30, blue: 0.25))
                .frame(width: diameter * 0.045, height: diameter * 0.045)
                .overlay(Circle().stroke(Color.white.opacity(0.6), lineWidth: 1))
        }
        .frame(width: diameter, height: diameter)
        .shadow(color: .black.opacity(0.18), radius: 8, x: 4, y: 4)
    }

    /// Decorative white waveform bars along the cover's bottom edge.
    private func waveformBars(width: CGFloat) -> some View {
        let heights: [CGFloat] = [0.35, 0.55, 0.8, 0.5, 0.95, 0.65, 1.0, 0.45,
                                  0.75, 0.9, 0.55, 0.85, 0.4, 0.7, 0.6, 0.95,
                                  0.5, 0.8, 0.45, 0.65, 0.9, 0.55, 0.75, 0.4]
        return HStack(alignment: .bottom, spacing: width * 0.012) {
            ForEach(Array(heights.enumerated()), id: \.offset) { _, height in
                Capsule()
                    .fill(Color.white.opacity(0.85))
                    .frame(width: width * 0.014, height: width * 0.07 * height)
            }
        }
        .padding(.bottom, width * 0.03)
        .allowsHitTesting(false)
    }

    private var shouldBounce: Bool { isArtworkPage && isPlaying && !reduceMotion }
    private var shadowOpacity: Double { isArtworkPage ? (isPlaying ? 0.34 : 0.18) : 0 }
    private var shadowRadius: CGFloat { isArtworkPage ? (isPlaying ? 26 : 14) : 0 }
    private var shadowOffset: CGFloat { isArtworkPage ? (isPlaying ? 15 : 8) : 0 }

    private func resetBounce() {
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) { bounceScale = 1 }
    }

    private func animateBounce() async {
        resetBounce()
        guard shouldBounce else { return }
        await Task.yield()
        guard !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: 0.17)) { bounceScale = 1.055 }
        do { try await Task.sleep(for: .milliseconds(170)) }
        catch { return }
        guard !Task.isCancelled else { return }
        if #available(iOS 17, *) {
            withAnimation(.spring(duration: 0.42, bounce: 0.24)) { bounceScale = 1 }
        } else {
            // iOS 16 has no duration/bounce spring API.
            withAnimation(.spring(response: 0.42, dampingFraction: 0.76)) { bounceScale = 1 }
        }
    }
}

struct PortraitArtworkFrameKey: PreferenceKey {
    static let defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if next.width > 0, next.height > 0 { value = next }
    }
}

struct PortraitLyricsEntranceID: Equatable {
    let expanded: Bool
    let trackID: Int?
    let prepared: Bool
}
#endif
