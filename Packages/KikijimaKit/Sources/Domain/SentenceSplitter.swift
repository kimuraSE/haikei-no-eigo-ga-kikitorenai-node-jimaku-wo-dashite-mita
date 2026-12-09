import Foundation

/// 確定したテキストを文に分ける（design D4）。
///
/// - `.` `?` `!` の直後に空白が来る位置で区切る。
/// - 終端記号で終わらない残りも 1 文として扱う（次の確定を待たない）。
/// - `Mr.` などの略語での誤分割は許容する。
public enum SentenceSplitter {
    private static let terminators: Set<Character> = [".", "?", "!"]

    public static func split(_ text: String) -> [String] {
        var sentences: [String] = []
        var current = ""
        let characters = Array(text)

        for (index, character) in characters.enumerated() {
            current.append(character)
            guard terminators.contains(character) else { continue }
            let next = index + 1 < characters.count ? characters[index + 1] : nil
            if next == nil || next!.isWhitespace {
                appendTrimmed(current, to: &sentences)
                current = ""
            }
        }
        appendTrimmed(current, to: &sentences)
        return sentences
    }

    private static func appendTrimmed(_ text: String, to sentences: inout [String]) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            sentences.append(trimmed)
        }
    }
}
