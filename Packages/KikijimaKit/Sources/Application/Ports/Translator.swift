/// 英文を日本語に訳す Port。端末内で訳すことは実装側の責務。
public protocol Translator: Sendable {
    func translate(_ english: String) async throws -> String
}
