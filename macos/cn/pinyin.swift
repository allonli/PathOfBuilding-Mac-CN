import Foundation

func pinyin(_ text: String) -> String {
    guard let latin = text.applyingTransform(.mandarinToLatin, reverse: false) else { return "" }
    let words = latin.folding(options: .diacriticInsensitive, locale: nil)
        .lowercased().split(separator: " ")
    return words.joined() + " " + String(words.compactMap { $0.first })
}

var output = ""
while let line = readLine() {
    var fields = line.components(separatedBy: "\t")
    guard fields.count == 4 else { fatalError("词表格式有误") }
    if fields[3].isEmpty {
        fields[3] = fields[2].applyingTransform(StringTransform("Hans-Hant"), reverse: false) ?? fields[2]
    }
    let searchable = ["gem", "node", "item"].contains(fields[0])
    let py = searchable ? pinyin(fields[2]) : ""
    let pyTW = searchable && fields[3] != fields[2] ? pinyin(fields[3]) : py
    output += (fields + [py, pyTW]).joined(separator: "\t") + "\n"
}
try output.write(toFile: CommandLine.arguments[1], atomically: true, encoding: .utf8)
