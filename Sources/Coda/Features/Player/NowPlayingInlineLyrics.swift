import SwiftUI

/// Picks the current and upcoming lyric lines for the compact playback-page
/// strip that sits under the song title. Kept free of SwiftUI so the same
/// rules can be unit-tested with the rest of CodaCore.
enum NowPlayingInlineLyricsResolver {
    struct Snapshot: Equatable {
        var current: String?
        var next: String?
        var translation: String?
        var placeholder: String?
        var currentIndex: Int?
    }

    static let reservedHeight: CGFloat = 88

    static func snapshot(
        lyrics: ParsedLyrics?,
        activeIndex: Int?,
        loadFailed: Bool,
        showTranslation: Bool
    ) -> Snapshot {
        guard let lyrics else {
            return Snapshot(placeholder: loadFailed ? "歌词加载失败" : "歌词加载中")
        }
        if lyrics.isInstrumental {
            return Snapshot(placeholder: "纯音乐，请欣赏")
        }
        if lyrics.isEmpty {
            return Snapshot(placeholder: "暂无歌词")
        }

        let startIndex: Int
        if let activeIndex, lyrics.lines.indices.contains(activeIndex) {
            startIndex = activeIndex
        } else {
            startIndex = 0
        }

        guard let currentIndex = firstNonEmptyIndex(in: lyrics.lines, from: startIndex) else {
            return Snapshot(placeholder: "暂无歌词")
        }

        let currentLine = lyrics.lines[currentIndex]
        let current = cleaned(currentLine.text)
        let nextIndex = firstNonEmptyIndex(in: lyrics.lines, from: currentIndex + 1)
        let next = nextIndex.map { cleaned(lyrics.lines[$0].text) }
        let translation: String?
        if showTranslation, let raw = currentLine.translation {
            let trimmed = cleaned(raw)
            translation = trimmed.isEmpty || trimmed == current ? nil : trimmed
        } else {
            translation = nil
        }
        return Snapshot(
            current: current,
            next: next,
            translation: translation,
            currentIndex: currentIndex
        )
    }

    private static func firstNonEmptyIndex(in lines: [LyricLine], from start: Int) -> Int? {
        guard start < lines.count else { return nil }
        for index in start..<lines.count {
            if !cleaned(lines[index].text).isEmpty { return index }
        }
        return nil
    }

    private static func cleaned(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

#if os(iOS)
/// Compact live lyrics under the portrait artwork title: current line plus the
/// next line, following `LyricsCursor` without mounting the full lyrics column.
struct NowPlayingInlineLyrics: View {
    var onOpenFullLyrics: () -> Void

    @EnvironmentObject private var player: PlayerService
    @ObservedObject private var lyricsCursor = PlayerService.shared.lyricsCursor
    @ObservedObject private var settings = SettingsManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let snapshot = NowPlayingInlineLyricsResolver.snapshot(
            lyrics: player.lyrics,
            activeIndex: lyricsCursor.activeIndex,
            loadFailed: player.lyricsLoadFailed,
            showTranslation: settings.showLyricsTranslation
        )
        Button(action: onOpenFullLyrics) {
            VStack(spacing: Theme.Spacing.tight) {
                if let placeholder = snapshot.placeholder {
                    Text(placeholder)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                } else {
                    if let current = snapshot.current {
                        Text(current)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                            .minimumScaleFactor(0.85)
                    }
                    if let translation = snapshot.translation {
                        Text(translation)
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.62))
                            .lineLimit(1)
                            .multilineTextAlignment(.center)
                    }
                    if let next = snapshot.next {
                        Text(next)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.48))
                            .lineLimit(1)
                            .multilineTextAlignment(.center)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .noFocusRing()
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: snapshot)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel(for: snapshot))
        .accessibilityHint("打开全屏歌词")
        .accessibilityIdentifier("portraitInlineLyrics")
        .accessibilityAddTraits(.updatesFrequently)
    }

    private func accessibilityLabel(for snapshot: NowPlayingInlineLyricsResolver.Snapshot) -> String {
        if let placeholder = snapshot.placeholder { return placeholder }
        var parts: [String] = []
        if let current = snapshot.current { parts.append(current) }
        if let translation = snapshot.translation { parts.append(translation) }
        if let next = snapshot.next { parts.append("下一句，\(next)") }
        return parts.joined(separator: "，")
    }
}
#endif
