import Testing
@testable import CodaCore

@Suite("Now playing inline lyrics")
struct NowPlayingInlineLyricsTests {
    private func lyrics(_ texts: [String], translations: [String?]? = nil, instrumental: Bool = false) -> ParsedLyrics {
        ParsedLyrics(
            lines: texts.enumerated().map { index, text in
                LyricLine(
                    id: index,
                    time: TimeInterval(index),
                    text: text,
                    translation: translations?[index],
                    romaji: nil,
                    furigana: nil,
                    words: nil,
                    background: nil,
                    agent: nil
                )
            },
            isInstrumental: instrumental
        )
    }

    @Test func loadingAndFailurePlaceholders() {
        let loading = NowPlayingInlineLyricsResolver.snapshot(
            lyrics: nil, activeIndex: nil, loadFailed: false, showTranslation: true
        )
        #expect(loading.placeholder == "歌词加载中")
        #expect(loading.current == nil)

        let failed = NowPlayingInlineLyricsResolver.snapshot(
            lyrics: nil, activeIndex: nil, loadFailed: true, showTranslation: true
        )
        #expect(failed.placeholder == "歌词加载失败")
    }

    @Test func instrumentalAndEmptyLyrics() {
        let instrumental = NowPlayingInlineLyricsResolver.snapshot(
            lyrics: lyrics([], instrumental: true),
            activeIndex: nil, loadFailed: false, showTranslation: true
        )
        #expect(instrumental.placeholder == "纯音乐，请欣赏")

        let empty = NowPlayingInlineLyricsResolver.snapshot(
            lyrics: lyrics([]),
            activeIndex: nil, loadFailed: false, showTranslation: true
        )
        #expect(empty.placeholder == "暂无歌词")
    }

    @Test func currentAndNextLinesFollowTheActiveIndex() {
        let parsed = lyrics(["让晚风轻轻吹送了落霞", "我已习惯每个傍晚去想她", "你在远方"])
        let beforeStart = NowPlayingInlineLyricsResolver.snapshot(
            lyrics: parsed, activeIndex: nil, loadFailed: false, showTranslation: false
        )
        #expect(beforeStart.current == "让晚风轻轻吹送了落霞")
        #expect(beforeStart.next == "我已习惯每个傍晚去想她")
        #expect(beforeStart.currentIndex == 0)

        let mid = NowPlayingInlineLyricsResolver.snapshot(
            lyrics: parsed, activeIndex: 1, loadFailed: false, showTranslation: false
        )
        #expect(mid.current == "我已习惯每个傍晚去想她")
        #expect(mid.next == "你在远方")
        #expect(mid.currentIndex == 1)

        let last = NowPlayingInlineLyricsResolver.snapshot(
            lyrics: parsed, activeIndex: 2, loadFailed: false, showTranslation: false
        )
        #expect(last.current == "你在远方")
        #expect(last.next == nil)
    }

    @Test func skipsBlankLinesAndShowsTranslationWhenEnabled() {
        let parsed = lyrics(
            ["  ", "第一句", "", "第二句"],
            translations: [nil, "First line", nil, "Second line"]
        )
        let snapshot = NowPlayingInlineLyricsResolver.snapshot(
            lyrics: parsed, activeIndex: 0, loadFailed: false, showTranslation: true
        )
        #expect(snapshot.current == "第一句")
        #expect(snapshot.translation == "First line")
        #expect(snapshot.next == "第二句")
        #expect(snapshot.currentIndex == 1)

        let hidden = NowPlayingInlineLyricsResolver.snapshot(
            lyrics: parsed, activeIndex: 1, loadFailed: false, showTranslation: false
        )
        #expect(hidden.translation == nil)
    }

    @Test func reservedHeightLeavesRoomForTwoLyricLines() {
        #expect(NowPlayingInlineLyricsResolver.reservedHeight >= 72)
    }
}
