import Foundation
import CoreGraphics
import CoreText
import ImageIO

// 每页 2048 像素，按实际使用的汉字分页。空白边缘避免缩放时采到相邻字。
let side = 64
let cell = 32
let pageSize = side * side
let pixels = side * cell

func generateAtlas(output: URL, input: URL) throws {
    let text = try String(contentsOf: input, encoding: .utf8)
    var scalars = Set(text.unicodeScalars.filter { $0.value >= 128 })
    try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
    // 硬编码界面和离线模型的输出也需要繁体字形。构建时生成映射，避免逐帧调用系统转写。
    let han = scalars.filter { (0x3400...0x9fff).contains($0.value) }.sorted().map { String($0) }
    let converted = han.joined(separator: "\n").applyingTransform(StringTransform("Hans-Hant"), reverse: false)!
    let variants = converted.components(separatedBy: "\n")
    precondition(variants.count == han.count)
    let table = zip(han, variants).filter { $0 != $1 }.map { "\($0)\t\($1)\n" }.joined()
    try table.write(to: output.appendingPathComponent("traditional.tsv"), atomically: true, encoding: .utf8)
    scalars.formUnion(converted.unicodeScalars.filter { $0.value >= 128 })
    // 笔记、昵称和搜索允许输入词表以外的汉字。常用字排在最前，额外的字图按需加载。
    var characters = scalars.sorted()
    for range in [0x3000...0x303f, 0xff01...0xff60, 0x4e00...0x9fff, 0x3400...0x4dbf] {
        for code in range {
            if let char = UnicodeScalar(code), !scalars.contains(char) { characters.append(char) }
        }
    }
    let font = CTFontCreateWithName("PingFangSC-Medium" as CFString, 29, nil)
    let attributes: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: 1)
    ]
    var mapping = "return {side = \(side), glyphs = {\n"
    for start in stride(from: 0, to: characters.count, by: pageSize) {
        guard let context = CGContext(data: nil, width: pixels, height: pixels,
                                      bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw CocoaError(.fileWriteUnknown)
        }
        context.setShouldSmoothFonts(false)
        context.setShouldAntialias(true)
        for i in start..<min(start + pageSize, characters.count) {
            let char = String(characters[i])
            let text = NSAttributedString(string: char, attributes: attributes)
            let line = CTLineCreateWithAttributedString(text)
            var ascent: CGFloat = 0
            var descent: CGFloat = 0
            let width = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, nil))
            let x = CGFloat(i % side * cell)
            // Core Graphics 坐标原点在左下角，SimpleGraphic 纹理原点在左上角。
            let y = CGFloat((side - 1 - (i - start) / side) * cell)
            context.textPosition = CGPoint(x: x + ((CGFloat(cell) - width) / 2).rounded(),
                                            y: y + ((CGFloat(cell) - ascent + descent) / 2).rounded())
            CTLineDraw(line, context)
            mapping += "[\"\(char)\"]=\(i),\n"
        }
        let file = output.appendingPathComponent("atlas-\(start / pageSize).png")
        guard let image = context.makeImage(),
              let destination = CGImageDestinationCreateWithURL(file as CFURL, "public.png" as CFString, 1, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
    }
    mapping += "}}\n"
    try mapping.write(to: output.appendingPathComponent("atlas.lua"), atomically: true, encoding: .utf8)
    print("中文字形数 \(characters.count)，图集页数 \((characters.count + pageSize - 1) / pageSize)")
}

guard CommandLine.arguments.count == 3 else {
    FileHandle.standardError.write(Data("用法：atlas <输出目录> <UTF-8 文本文件>\n".utf8))
    exit(2)
}
try generateAtlas(output: URL(fileURLWithPath: CommandLine.arguments[1]),
                  input: URL(fileURLWithPath: CommandLine.arguments[2]))
