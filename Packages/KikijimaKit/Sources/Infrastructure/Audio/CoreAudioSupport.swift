import CoreAudio
import Foundation

/// Core Audio の呼び出しが失敗したことを表す。
struct CoreAudioError: Error, CustomStringConvertible {
    let operation: String
    let status: OSStatus

    var description: String { "\(operation) が失敗しました (OSStatus \(status))" }
}

func checkStatus(_ status: OSStatus, _ operation: String) throws {
    guard status == noErr else { throw CoreAudioError(operation: operation, status: status) }
}

extension AudioObjectID {
    static let systemObject = AudioObjectID(kAudioObjectSystemObject)

    static func globalAddress(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    func readValue<T>(_ selector: AudioObjectPropertySelector, initial: T) throws -> T {
        var address = Self.globalAddress(selector)
        var value = initial
        var size = UInt32(MemoryLayout<T>.size)
        let status = withUnsafeMutablePointer(to: &value) {
            AudioObjectGetPropertyData(self, &address, 0, nil, &size, $0)
        }
        try checkStatus(status, "AudioObjectGetPropertyData(\(selector))")
        return value
    }

    func readObjectIDs(_ selector: AudioObjectPropertySelector) throws -> [AudioObjectID] {
        var address = Self.globalAddress(selector)
        var size: UInt32 = 0
        try checkStatus(AudioObjectGetPropertyDataSize(self, &address, 0, nil, &size), "AudioObjectGetPropertyDataSize(\(selector))")
        let stride = MemoryLayout<AudioObjectID>.stride
        var ids = [AudioObjectID](repeating: AudioObjectID(kAudioObjectUnknown), count: Int(size) / stride)
        try checkStatus(AudioObjectGetPropertyData(self, &address, 0, nil, &size, &ids), "AudioObjectGetPropertyData(\(selector))")
        return Array(ids.prefix(Int(size) / stride))
    }

    func readString(_ selector: AudioObjectPropertySelector) throws -> String {
        var address = Self.globalAddress(selector)
        var reference: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = withUnsafeMutablePointer(to: &reference) {
            AudioObjectGetPropertyData(self, &address, 0, nil, &size, $0)
        }
        try checkStatus(status, "AudioObjectGetPropertyData(\(selector))")
        guard let reference else { throw CoreAudioError(operation: "文字列プロパティ \(selector)", status: -1) }
        return reference.takeRetainedValue() as String
    }
}
