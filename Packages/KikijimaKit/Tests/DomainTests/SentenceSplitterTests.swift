import Testing
@testable import Domain

@Suite("文の分割")
struct SentenceSplitterTests {
    @Test("複数の文を終端記号と空白で分ける")
    func splitsMultipleSentences() {
        #expect(SentenceSplitter.split("Hello there. How are you? Great!") == ["Hello there.", "How are you?", "Great!"])
    }

    @Test("終端記号のない残りも1文にする")
    func keepsUnterminatedRemainder() {
        #expect(SentenceSplitter.split("This is done. and this is not") == ["This is done.", "and this is not"])
    }

    @Test("終端記号で終わらない1文")
    func singleUnterminatedSentence() {
        #expect(SentenceSplitter.split("so the key idea") == ["so the key idea"])
    }

    @Test("小数点など、直後に空白がない記号では分けない")
    func doesNotSplitInsideNumbers() {
        #expect(SentenceSplitter.split("It costs 3.5 dollars. Yes.") == ["It costs 3.5 dollars.", "Yes."])
    }

    @Test("空文字・空白だけなら文はない", arguments: ["", "   ", "\n\t"])
    func emptyInputs(_ text: String) {
        #expect(SentenceSplitter.split(text).isEmpty)
    }

    @Test("前後の空白は取り除く")
    func trimsWhitespace() {
        #expect(SentenceSplitter.split("  Hi.   There.  ") == ["Hi.", "There."])
    }
}
