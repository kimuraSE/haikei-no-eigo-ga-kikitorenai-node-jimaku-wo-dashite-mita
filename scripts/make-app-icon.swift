// アイコンの元画像から、アプリのアイコン（AppIcon.appiconset）を書き出す。
//
// 使い方（リポジトリのどこからでも）: swift scripts/make-app-icon.swift
//
// 元画像（Design/AppIcon/source.jpg）は全面を絵で埋めた正方形なので、
// macOS のアイコンの形に整える。1024 のキャンバスの中央 824×824 を角丸の四角
// （超楕円）で切り抜き、周りを透明にして控えめな影を付ける。

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let repoRoot = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let sourceURL = repoRoot.appendingPathComponent("Design/AppIcon/source.jpg")
let catalogURL = repoRoot.appendingPathComponent("App/Assets.xcassets")
let iconSetURL = catalogURL.appendingPathComponent("AppIcon.appiconset")

/// 基準のキャンバスと、その中のアイコン本体の大きさ（macOS のアイコンの標準的な余白）。
let canvas: CGFloat = 1024
let body: CGFloat = 824
/// 書き出すポイント数。それぞれ @1x と @2x を作る。
let pointSizes = [16, 32, 128, 256, 512]

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("エラー: \(message)\n".utf8))
    exit(1)
}

func loadSource() -> CGImage {
    guard let src = CGImageSourceCreateWithURL(sourceURL as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
        fail("元画像を読めません: \(sourceURL.path)")
    }
    return image
}

/// 超楕円（|x|^n + |y|^n = 1）で角丸の四角を作る。n が大きいほど四角に近い。
func squirclePath(in rect: CGRect, exponent n: CGFloat = 5, steps: Int = 720) -> CGPath {
    let path = CGMutablePath()
    let (cx, cy, rx, ry) = (rect.midX, rect.midY, rect.width / 2, rect.height / 2)
    for i in 0..<steps {
        let t = 2 * CGFloat.pi * CGFloat(i) / CGFloat(steps)
        let (c, s) = (cos(t), sin(t))
        let x = cx + rx * pow(abs(c), 2 / n) * (c < 0 ? -1 : 1)
        let y = cy + ry * pow(abs(s), 2 / n) * (s < 0 ? -1 : 1)
        i == 0 ? path.move(to: CGPoint(x: x, y: y)) : path.addLine(to: CGPoint(x: x, y: y))
    }
    path.closeSubpath()
    return path
}

func renderIcon(from source: CGImage, pixels: Int) -> CGImage {
    guard let context = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { fail("描画の準備に失敗しました") }

    context.interpolationQuality = .high
    let scale = CGFloat(pixels) / canvas
    context.scaleBy(x: scale, y: scale)

    let inset = (canvas - body) / 2
    let bodyRect = CGRect(x: inset, y: inset, width: body, height: body)
    let shape = squirclePath(in: bodyRect)

    // 影: 形を塗りつぶして影だけを落とす（本体は上から絵で覆う）。
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -10), blur: 24,
                      color: CGColor(gray: 0, alpha: 0.35))
    context.addPath(shape)
    context.setFillColor(CGColor(gray: 0, alpha: 1))
    context.fillPath()
    context.restoreGState()

    // 本体: 角丸の四角で切り抜いて元画像を描く。
    context.saveGState()
    context.addPath(shape)
    context.clip()
    context.draw(source, in: bodyRect)
    context.restoreGState()

    guard let image = context.makeImage() else { fail("画像の作成に失敗しました") }
    return image
}

func writePNG(_ image: CGImage, to url: URL) {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        fail("書き出せません: \(url.path)")
    }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { fail("書き出しに失敗しました: \(url.path)") }
}

func writeJSON(_ object: Any, to url: URL) {
    do {
        let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: url)
    } catch {
        fail("書き出しに失敗しました: \(url.path) (\(error))")
    }
}

// MARK: - 実行

let source = loadSource()
do {
    try FileManager.default.createDirectory(at: iconSetURL, withIntermediateDirectories: true)
} catch {
    fail("フォルダを作れません: \(iconSetURL.path) (\(error))")
}

let info: [String: Any] = ["author": "xcode", "version": 1]
var entries: [[String: String]] = []
for size in pointSizes {
    for factor in [1, 2] {
        let suffix = factor == 1 ? "" : "@2x"
        let filename = "icon_\(size)x\(size)\(suffix).png"
        writePNG(renderIcon(from: source, pixels: size * factor), to: iconSetURL.appendingPathComponent(filename))
        entries.append(["filename": filename, "idiom": "mac", "scale": "\(factor)x", "size": "\(size)x\(size)"])
    }
}

writeJSON(["images": entries, "info": info], to: iconSetURL.appendingPathComponent("Contents.json"))
writeJSON(["info": info], to: catalogURL.appendingPathComponent("Contents.json"))
print("書き出しました: \(iconSetURL.path)（\(entries.count) 枚）")
