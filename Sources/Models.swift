import Foundation
import SwiftUI

enum ExpenseCategory: String, CaseIterable, Codable, Identifiable {
    case food, transport, shopping, daily, housing, entertainment, medical, communication, education, social, other

    var id: String { rawValue }

    var label: String {
        switch self {
        case .food: return "餐饮"
        case .transport: return "交通"
        case .shopping: return "购物"
        case .daily: return "日用"
        case .housing: return "住房"
        case .entertainment: return "娱乐"
        case .medical: return "医疗"
        case .communication: return "通讯"
        case .education: return "教育"
        case .social: return "人情"
        case .other: return "其他"
        }
    }

    var glyph: String {
        switch self {
        case .food: return "餐"
        case .transport: return "行"
        case .shopping: return "购"
        case .daily: return "用"
        case .housing: return "居"
        case .entertainment: return "娱"
        case .medical: return "医"
        case .communication: return "联"
        case .education: return "学"
        case .social: return "礼"
        case .other: return "杂"
        }
    }

    var color: Color {
        switch self {
        case .food: return Color(hex: 0xD97745)
        case .transport: return Color(hex: 0x4D8C9E)
        case .shopping: return Color(hex: 0xC76D88)
        case .daily: return Color(hex: 0x8B9D62)
        case .housing: return Color(hex: 0x8E7864)
        case .entertainment: return Color(hex: 0x8468A8)
        case .medical: return Color(hex: 0x4E9A85)
        case .communication: return Color(hex: 0x5F87B8)
        case .education: return Color(hex: 0xB08A3C)
        case .social: return Color(hex: 0xCF6A6A)
        case .other: return Color(hex: 0x8C8B85)
        }
    }
}

struct LedgerEntry: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var amountCents: Int
    var category: ExpenseCategory
    var date: Date
    var note: String
    var createdAt: Date = Date()
    var receiptPath: String? = nil
}

struct EntryDraft: Identifiable {
    let id = UUID()
    var entry: LedgerEntry
    var rawText: String? = nil
    let isNew: Bool
}

struct CategorySpend: Identifiable {
    var id: ExpenseCategory { category }
    let category: ExpenseCategory
    let totalCents: Int
    let count: Int
}

enum StatsPeriod: String, CaseIterable, Identifiable {
    case week, month
    var id: String { rawValue }
    var title: String { self == .week ? "本周" : "本月" }
    var headerTitle: String { self == .week ? "本周支出" : "本月支出" }
}

struct PeriodSummary {
    let period: StatsPeriod
    let anchor: Date
    let start: Date
    let end: Date
    let totalCents: Int
    let count: Int
    let dailyTotals: [Int]
    let categories: [CategorySpend]
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}
