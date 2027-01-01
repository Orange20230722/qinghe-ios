import Foundation

enum TextNormalizer {
    static func normalize(_ input: String) -> String {
        var output = String.UnicodeScalarView()
        for scalar in input.unicodeScalars {
            switch scalar.value {
            case 0xFF10...0xFF19: output.append(UnicodeScalar(scalar.value - 0xFEE0)!)
            case 0xFF0E: output.append(".")
            case 0xFF0C: output.append(",")
            case 0xFF1A: output.append(":")
            case 0xFF0F: output.append("/")
            case 0xFF0D, 0x2014, 0x2013, 0x2212: output.append("-")
            case 0xFF08: output.append("(")
            case 0xFF09: output.append(")")
            case 0x00A0, 0x3000: output.append(" ")
            case 0xFFE5: output.append("¥")
            default: output.append(scalar)
            }
        }
        return String(output).replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
    }
}

enum Money {
    static func formatYuan(_ cents: Int, withSymbol: Bool = true) -> String {
        let safe = abs(cents)
        let whole = String(safe / 100)
        var grouped = ""
        for (index, ch) in whole.enumerated() {
            if index > 0 && (whole.count - index) % 3 == 0 { grouped.append(",") }
            grouped.append(ch)
        }
        let fractional = String(format: "%02d", safe % 100)
        return "\(cents < 0 ? "-" : "")\(withSymbol ? "¥" : "")\(grouped).\(fractional)"
    }

    static func plainYuan(_ cents: Int) -> String {
        "\(abs(cents) / 100).\(String(format: "%02d", abs(cents) % 100))"
    }

    static func parsePositive(_ raw: String) -> Int? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return nil }
        for token in ["¥", "￥", "RMB", "CNY", "元"] {
            s = s.replacingOccurrences(of: token, with: "", options: .caseInsensitive)
        }
        s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.contains(where: { $0.isWhitespace }) { return nil }
        if s.hasPrefix("-") || s.hasPrefix("+") { return nil }
        let decimalComma = s.range(of: #"^\d+,\d{1,2}$"#, options: .regularExpression) != nil
        if !s.contains(".") && decimalComma { s = s.replacingOccurrences(of: ",", with: ".") }
        var separatorCount = 0
        for ch in s {
            if ch.isNumber { continue }
            if ch == "." { separatorCount += 1; if separatorCount > 1 { return nil }; continue }
            if ch == "," { continue }
            return nil
        }
        let hasDot = s.contains(".")
        let normalized: String
        if hasDot {
            let wholeRaw = String(s.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)[0])
            if wholeRaw.contains(",") {
                let validGroups = wholeRaw.range(of: #"^\d{1,3}(,\d{3})+$"#, options: .regularExpression) != nil
                if !validGroups { return nil }
            }
            normalized = s
        } else {
            normalized = s.replacingOccurrences(of: ",", with: "")
        }
        let parts = normalized.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        let wholePart = parts[0].replacingOccurrences(of: ",", with: "")
        guard !wholePart.isEmpty, wholePart.count <= 8, wholePart.allSatisfy({ $0.isNumber }), let whole = Int(wholePart) else { return nil }
        let frac = parts.count > 1 ? parts[1] : ""
        guard frac.count <= 2, frac.allSatisfy({ $0.isNumber }) else { return nil }
        let fraction = Int(frac.padding(toLength: 2, withPad: "0", startingAt: 0)) ?? 0
        let result = whole * 100 + fraction
        return (1...99_999_999_999).contains(result) ? result : nil
    }
}
