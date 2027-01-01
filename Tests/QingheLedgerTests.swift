import XCTest
@testable import QingheLedger

final class QingheLedgerTests: XCTestCase {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        c.locale = Locale(identifier: "zh_CN")
        c.firstWeekday = 2
        return c
    }

    private func day(_ string: String) -> Date {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = TimeZone(secondsFromGMT: 0)!
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: string)!
    }

    private func entry(_ id: Int, _ cents: Int, _ category: ExpenseCategory, _ date: String) -> LedgerEntry {
        LedgerEntry(
            id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", id))!,
            amountCents: cents, category: category, date: day(date),
            note: "test-\(id)", createdAt: day(date)
        )
    }

    func testMoneyFormatsWithoutFloatingPoint() {
        XCTAssertEqual(Money.formatYuan(0), "¥0.00")
        XCTAssertEqual(Money.formatYuan(123456), "¥1,234.56")
        XCTAssertEqual(Money.formatYuan(-100001), "-¥1,000.01")
        XCTAssertEqual(Money.plainYuan(123456), "1234.56")
    }

    func testMoneyParsesValidCurrency() {
        XCTAssertEqual(Money.parsePositive("12.34"), 1234)
        XCTAssertEqual(Money.parsePositive("  ￥ 12.34 元 "), 1234)
        XCTAssertEqual(Money.parsePositive("1,234.56"), 123456)
        XCTAssertEqual(Money.parsePositive("12,34"), 1234)
        XCTAssertEqual(Money.parsePositive("RMB 88"), 8800)
        XCTAssertEqual(Money.parsePositive(TextNormalizer.normalize("１２．３４")), 1234)
    }

    func testMoneyRejectsMalformedInput() {
        for bad in ["", " ", "0", "0.00", "-1.20", "+2", "12.345", "abc", "1.2.3", "12 34", "¥", "1e3", ".50", "1,23.45"] {
            XCTAssertNil(Money.parsePositive(bad), "Should reject \(bad)")
        }
    }

    func testRestaurantReceipt() {
        let raw = """
        欢迎光临
        青禾面馆
        日期：2027-01-01 12:36
        牛肉面 28.00
        可乐 6.00
        小计 34.00
        优惠 -2.00
        实付：¥32.00
        谢谢惠顾
        """
        let result = ReceiptParser.parse(raw, today: day("2027-01-01"), calendar: calendar)
        XCTAssertEqual(result.amountCents, 3200)
        XCTAssertEqual(result.date, day("2027-01-01"))
        XCTAssertEqual(result.category, .food)
        XCTAssertEqual(result.note, "青禾面馆")
    }

    func testSupermarketTotalAndChineseDate() {
        let r = ReceiptParser.parse("永辉超市\n2026年12月31日\n合计 1,234.50", today: day("2027-01-01"), calendar: calendar)
        XCTAssertEqual(r.amountCents, 123450)
        XCTAssertEqual(r.date, day("2026-12-31"))
        XCTAssertEqual(r.category, .daily)
        XCTAssertEqual(r.note, "永辉超市")
    }

    func testPaymentScreenshot() {
        let r = ReceiptParser.parse("支付成功\n美团\n-25.80\n支付方式 零钱\n支付时间 2027年1月1日 13:20:00", today: day("2027-01-01"), calendar: calendar)
        XCTAssertEqual(r.amountCents, 2580)
        XCTAssertEqual(r.date, day("2027-01-01"))
        XCTAssertEqual(r.category, .food)
        XCTAssertEqual(r.note, "美团")
    }

    func testShortDateWrapsPreviousYear() {
        let r = ReceiptParser.parse("12月31日\n瑞幸咖啡 ¥18.00", today: day("2027-01-01"), calendar: calendar)
        XCTAssertEqual(r.date, day("2026-12-31"))
        XCTAssertEqual(r.amountCents, 1800)
        XCTAssertEqual(r.category, .food)
    }

    func testDiscountsDoNotBeatPaidTotal() {
        XCTAssertEqual(ReceiptParser.parse("原价 99.00\n优惠 20.00\n实付 79.00", today: day("2027-01-01"), calendar: calendar).amountCents, 7900)
        XCTAssertEqual(ReceiptParser.parse("合计 50", today: day("2027-01-01"), calendar: calendar).amountCents, 5000)
    }

    func testLabeledDateWinsAndEmptyTextIsSafe() {
        let r = ReceiptParser.parse("订单号 2027-01-02\n支付时间 2027-01-01 09:00\n合计 10.00", today: day("2027-01-01"), calendar: calendar)
        XCTAssertEqual(r.date, day("2027-01-01"))
        let empty = ReceiptParser.parse("", today: day("2027-01-01"), calendar: calendar)
        XCTAssertNil(empty.amountCents)
        XCTAssertNil(empty.date)
        XCTAssertEqual(empty.category, .other)
        XCTAssertEqual(empty.note, "")
    }

    func testCategoriesAndFullWidthInput() {
        let cases: [(String, ExpenseCategory)] = [
            ("滴滴出行", .transport), ("淘宝旗舰店", .shopping), ("全家便利店", .daily),
            ("房租", .housing), ("万达影城 电影票", .entertainment), ("人民医院 挂号", .medical),
            ("中国移动 话费", .communication), ("驾校报名 学费", .education), ("新年红包", .social),
            ("不清楚的商户", .other),
        ]
        for (text, expected) in cases { XCTAssertEqual(CategoryClassifier.classify(text), expected, text) }
        let r = ReceiptParser.parse("２０２６/１２/３１\n合计 ￥８８．００", today: day("2027-01-01"), calendar: calendar)
        XCTAssertEqual(r.amountCents, 8800)
        XCTAssertEqual(r.date, day("2026-12-31"))
    }

    private lazy var entries: [LedgerEntry] = [
        entry(1, 1200, .food, "2026-12-27"),
        entry(2, 2800, .food, "2026-12-28"),
        entry(3, 500, .transport, "2026-12-29"),
        entry(4, 700, .food, "2026-12-31"),
        entry(5, 9900, .transport, "2027-01-01"),
        entry(6, 300, .social, "2027-01-03"),
        entry(7, 400, .medical, "2027-01-04"),
        entry(8, 5500, .shopping, "2027-01-15"),
    ]

    func testMondayBasedWeekAcrossYear() {
        let today = day("2027-01-01")
        XCTAssertEqual(LedgerStats.startOfWeek(today, calendar: calendar), day("2026-12-28"))
        let range = LedgerStats.range(.week, today, calendar: calendar)
        XCTAssertEqual(range.start, day("2026-12-28"))
        XCTAssertEqual(range.end, day("2027-01-03"))
    }

    func testWeeklySummaryAndCategorySort() {
        let s = LedgerStats.summarize(entries, period: .week, anchor: day("2027-01-01"), calendar: calendar)
        XCTAssertEqual(s.totalCents, 14200)
        XCTAssertEqual(s.count, 5)
        XCTAssertEqual(s.dailyTotals, [2800, 500, 0, 700, 9900, 0, 300])
        XCTAssertEqual(s.categories.map { $0.category }, [.transport, .food, .social])
        XCTAssertEqual(s.categories.map { $0.totalCents }, [10400, 3500, 300])
    }

    func testMonthlySummaryExcludesOtherMonths() {
        let s = LedgerStats.summarize(entries, period: .month, anchor: day("2027-01-01"), calendar: calendar)
        XCTAssertEqual(s.start, day("2027-01-01"))
        XCTAssertEqual(s.end, day("2027-01-31"))
        XCTAssertEqual(s.dailyTotals.count, 31)
        XCTAssertEqual(s.totalCents, 16100)
        XCTAssertEqual(s.count, 4)
        XCTAssertEqual(s.dailyTotals[0], 9900)
        XCTAssertEqual(s.dailyTotals[14], 5500)
    }

    func testPeriodNavigationAndTotals() {
        let today = day("2027-01-01")
        XCTAssertEqual(LedgerStats.shift(.week, today, by: -1, calendar: calendar), day("2026-12-21"))
        XCTAssertEqual(LedgerStats.shift(.month, today, by: -1, calendar: calendar), day("2026-12-01"))
        let month = LedgerStats.normalizeAnchor(.month, today, calendar: calendar)
        XCTAssertFalse(LedgerStats.canGoNext(.month, anchor: month, today: today, calendar: calendar))
        XCTAssertTrue(LedgerStats.canGoNext(.month, anchor: LedgerStats.shift(.month, month, by: -1, calendar: calendar), today: today, calendar: calendar))
        XCTAssertEqual(LedgerStats.totalOn(entries, date: today, calendar: calendar), 9900)
        XCTAssertEqual(LedgerStats.totalInRange(entries, start: day("2027-01-01"), end: day("2027-01-03"), calendar: calendar), 10200)
        let empty = LedgerStats.summarize([], period: .week, anchor: today, calendar: calendar)
        XCTAssertEqual(empty.totalCents, 0)
        XCTAssertEqual(empty.dailyTotals, Array(repeating: 0, count: 7))
        XCTAssertTrue(empty.categories.isEmpty)
    }
}
