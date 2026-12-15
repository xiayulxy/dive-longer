import Foundation

func catalog(_ locale: String) throws -> [String: String] {
    let url = URL(fileURLWithPath: "Resources/\(locale).lproj/Localizable.strings")
    let data = try Data(contentsOf: url)
    let result = try PropertyListSerialization.propertyList(from: data, format: nil)
    let strings = result as! [String: String]
    let entries = String(decoding: data, as: UTF8.self).split(separator: "\n").filter {
        $0.trimmingCharacters(in: .whitespaces).hasPrefix("\"")
    }
    precondition(entries.count == strings.count, "Duplicate keys in \(locale)")
    return strings
}

let en = try catalog("en")
let zh = try catalog("zh-Hans")
let matcher = try NSRegularExpression(pattern: #"\bL\("([^"]+)"\)"#)
var keys = Set<String>()
for path in try FileManager.default.contentsOfDirectory(atPath: "Sources") where path.hasSuffix(".swift") {
    let source = try String(contentsOfFile: "Sources/" + path, encoding: .utf8) as NSString
    let matches = matcher.matches(in: source as String, range: NSRange(location: 0, length: source.length))
    for match in matches { keys.insert(source.substring(with: match.range(at: 1))) }
}
precondition(!keys.isEmpty)
for (name, values) in [("en", en), ("zh-Hans", zh)] {
    let mismatch = keys.symmetricDifference(values.keys)
    precondition(mismatch.isEmpty, "\(name) has missing or unused keys: \(mismatch)")
    for key in keys {
        precondition(values[key]?.isEmpty == false, "Empty \(name) translation for \(key)")
    }
}
print("PASS \(keys.count) app strings in English and Simplified Chinese")
