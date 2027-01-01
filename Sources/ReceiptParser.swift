import Foundation

struct ParsedReceipt: Equatable {
    let amountCents: Int?
    let date: Date?
    let category: ExpenseCategory
    let note: String
}

/// Local deterministic parser, a direct Swift port of the tested Android rules.
/// OCR fallible; every result is shown in an editable confirmation form before saving.
enum ReceiptParser {
    private static let strongLabels = ["实付金额", "实付款", "实付", "合计金额", "合计", "总计", "总金额", "应付金额", "应付", "应收金额", "应收", "支付金额", "交易金额", "消费金额", "订单金额", "付款金额", "结算金额", "总额", "grand total", "total", "amount paid", "amount"]
    private static let mediumLabels = ["小计", "subtotal", "付款", "支付"]
    private static let negativeLabels = ["优惠", "折扣", "减免", "满减", "立减", "找零", "找赎", "原价", "已优惠", "红包抵扣", "积分抵扣", "discount", "change"]
    private static let dateLabels = ["支付时间", "付款时间", "交易时间", "消费时间", "下单时间", "开票日期", "交易日期", "账单日期", "日期", "时间", "date"]
    private static let genericNote: Set<String> = ["支付成功", "支付完成", "付款成功", "交易成功", "账单详情", "交易详情", "全部账单", "当前状态", "微信支付", "支付宝", "零钱", "零钱通", "花呗", "信用卡", "储蓄卡", "银行卡", "余额宝", "收银台", "电子发票", "开具电子发票", "欢迎光临", "谢谢惠顾", "请保留小票", "商品详情", "支付方式", "付款方式", "商户名称", "收款方", "收款单位", "商户全称", "查看更多", "查看明细"]
    private static let noteNoise = ["合计", "总计", "金额", "¥", "￥", "单号", "订单号", "交易号", "日期", "时间", "电话", "地址", "收银", "欢迎", "谢谢", "二维码", "编号", "数量", "规格", "折扣", "优惠", "发票", "流水", "备注", "终端号", "会员号"]

    private struct AmountCandidate { let cents: Int; let score: Int; let position: Int }
    private struct DateCandidate { let date: Date; let score: Int; let position: Int }

    private static func regex(_ pattern: String) -> NSRegularExpression {
        // Patterns are compile-time constants in this type.
        try! NSRegularExpression(pattern: pattern)
    }

    private static func group(_ match: NSTextCheckingResult, _ index: Int, _ ns: NSString) -> String {
        let range = match.range(at: index)
        return range.location == NSNotFound ? "" : ns.substring(with: range)
    }

    private static func blank(_ pattern: String, in input: String) -> String {
        let ns = input as NSString
        let all = NSRange(location: 0, length: ns.length)
        let mutable = NSMutableString(string: input)
        for match in regex(pattern).matches(in: input, range: all).reversed() {
            mutable.replaceCharacters(in: match.range, with: String(repeating: " ", count: match.range.length))
        }
        return mutable as String
    }

    static func parse(_ rawText: String, today: Date = Date(), calendar: Calendar = LedgerCalendar.current) -> ParsedReceipt {
        let normalized = TextNormalizer.normalize(rawText)
        let lines = normalized.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let amount = amountFrom(lines)
        let date = dateFrom(lines, today: today, calendar: calendar)
        let note = noteFrom(lines)
        let context = note + "\n" + normalized
        return ParsedReceipt(amountCents: amount, date: date, category: CategoryClassifier.classify(context), note: note)
    }

    private static func amountFrom(_ lines: [String]) -> Int? {
        let tokenRegex = regex(#"(?<![0-9A-Za-z])([¥]?\s*)(\d{1,3}(?:,\d{3})+|\d{1,9})(?:([.,])(\d{1,2}))?(?![0-9A-Za-z])"#)
        var candidates: [AmountCandidate] = []
        var offset = 0
        for line in lines {
            let scrubbed = blank(#"(?<!\d)20\d{2}\s*[-/.年]\s*\d{1,2}\s*[-/.月]\s*\d{1,2}\s*日?"#, in: line)
            let ns = scrubbed as NSString
            let full = NSRange(location: 0, length: ns.length)
            for match in tokenRegex.matches(in: scrubbed, range: full) {
                let symbol = group(match, 1, ns).contains("¥")
                let integer = group(match, 2, ns)
                let sep = group(match, 3, ns)
                let frac = group(match, 4, ns)
                let hasDecimal = !sep.isEmpty && !frac.isEmpty
                let prefix = String(ns.substring(to: match.range.location).suffix(16)).lowercased()
                let strongHit = strongLabels.contains { prefix.contains($0) }
                let mediumHit = mediumLabels.contains { prefix.contains($0) }
                if !hasDecimal && !symbol && !strongHit { continue }
                var score = 0
                if strongHit { score += 150 }
                if mediumHit { score += 75 }
                if symbol { score += 36 }
                if hasDecimal { score += 18 }
                if negativeLabels.contains(where: { prefix.contains($0) }) && !strongHit { score -= 190 }
                if mediumHit && line.contains("优惠") { score -= 60 }
                guard let cents = parseExtractedMoney(integer: integer, sep: sep, frac: frac), (1...99_999_999_999).contains(cents) else { continue }
                candidates.append(AmountCandidate(cents: cents, score: score, position: offset + match.range.location))
            }
            offset += ns.length + 1
        }
        let best = candidates.max { a, b in
            if a.score != b.score { return a.score < b.score }
            if a.cents != b.cents { return a.cents < b.cents }
            return a.position > b.position
        }
        guard let best, best.score >= 15 else { return nil }
        return best.cents
    }

    private static func parseExtractedMoney(integer: String, sep: String, frac: String) -> Int? {
        if sep.isEmpty { return Money.parsePositive(integer) }
        return Money.parsePositive(integer + (sep == "," ? "." : sep) + frac)
    }

    private static func dateFrom(_ lines: [String], today: Date, calendar: Calendar) -> Date? {
        let fullRegex = regex(#"(?<!\d)(20\d{2})\s*[-/.年]\s*(\d{1,2})\s*[-/.月]\s*(\d{1,2})\s*日?"#)
        let shortRegex = regex(#"(?<!\d)(\d{1,2})\s*月\s*(\d{1,2})\s*日"#)
        let slashShortRegex = regex(#"(?<![\d/.])(\d{1,2})[-/.](\d{1,2})(?![\d/.])"#)
        let compactRegex = regex(#"(?<!\d)(20\d{2})(\d{2})(\d{2})(?!\d)"#)
        let currentYear = calendar.component(.year, from: today)
        var candidates: [DateCandidate] = []
        var offset = 0
        for line in lines {
            let ns = line as NSString
            let lineRange = NSRange(location: 0, length: ns.length)
            let label = dateLabels.contains { line.lowercased().contains($0) }
            let lineBonus = label ? 100 : 0
            let fullMatches = fullRegex.matches(in: line, range: lineRange)
            if !fullMatches.isEmpty {
                for match in fullMatches {
                    guard let y = Int(group(match, 1, ns)), let m = Int(group(match, 2, ns)), let d = Int(group(match, 3, ns)),
                          let date = safeDate(y, m, d, today: today, calendar: calendar) else { continue }
                    candidates.append(DateCandidate(date: date, score: 40 + lineBonus, position: offset + match.range.location))
                }
                offset += ns.length + 1
                continue
            }
            if label || line.contains("日期") || line.contains("时间") {
                for match in slashShortRegex.matches(in: line, range: lineRange) {
                    guard let m = Int(group(match, 1, ns)), let d = Int(group(match, 2, ns)),
                          let date = safeDate(currentYear, m, d, today: today, calendar: calendar) else { continue }
                    candidates.append(DateCandidate(date: date, score: 25 + lineBonus, position: offset + match.range.location))
                }
            }
            for match in shortRegex.matches(in: line, range: lineRange) {
                guard let m = Int(group(match, 1, ns)), let d = Int(group(match, 2, ns)) else { continue }
                guard var date = safeDate(currentYear, m, d, today: today, calendar: calendar) else { continue }
                if let futureLimit = calendar.date(byAdding: .day, value: 7, to: today), date > futureLimit {
                    guard let previousYear = safeDate(currentYear - 1, m, d, today: today, calendar: calendar) else { continue }
                    date = previousYear
                }
                candidates.append(DateCandidate(date: date, score: 70 + lineBonus, position: offset + match.range.location))
            }
            if label {
                for match in compactRegex.matches(in: line, range: lineRange) {
                    guard let y = Int(group(match, 1, ns)), let m = Int(group(match, 2, ns)), let d = Int(group(match, 3, ns)),
                          let date = safeDate(y, m, d, today: today, calendar: calendar) else { continue }
                    candidates.append(DateCandidate(date: date, score: 55 + lineBonus, position: offset + match.range.location))
                }
            }
            offset += ns.length + 1
        }
        return candidates.max { a, b in
            if a.score != b.score { return a.score < b.score }
            return a.position > b.position
        }?.date
    }

    private static func safeDate(_ year: Int, _ month: Int, _ day: Int, today: Date, calendar: Calendar) -> Date? {
        let currentYear = calendar.component(.year, from: today)
        guard (2000...(currentYear + 1)).contains(year) else { return nil }
        let components = DateComponents(year: year, month: month, day: day)
        guard let date = calendar.date(from: components) else { return nil }
        let check = calendar.dateComponents([.year, .month, .day], from: date)
        guard check.year == year, check.month == month, check.day == day else { return nil }
        return calendar.startOfDay(for: date)
    }

    private static func noteFrom(_ lines: [String]) -> String {
        let trimSet = CharacterSet(charactersIn: " ·-_|:：")
        for line in lines {
            let clean = line.trimmingCharacters(in: trimSet)
            if !(2...32).contains(clean.count) { continue }
            if genericNote.contains(clean) { continue }
            if clean.contains("¥") || clean.contains("￥") { continue }
            if noteNoise.contains(where: { clean.contains($0) }) { continue }
            let digits = clean.filter { $0.isNumber }.count
            if digits > clean.count / 2 { continue }
            if clean.hasPrefix("+") || clean.hasPrefix("-") { continue }
            let allowed = clean.filter { $0.isLetter || $0.isNumber }.count
            if allowed < 2 { continue }
            return String(clean.prefix(40))
        }
        return ""
    }
}
