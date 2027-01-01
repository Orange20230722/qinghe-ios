import SwiftUI

enum LumaStyle {
    static let green = Color(hex: 0x315C4C)
    static let deepGreen = Color(hex: 0x24483B)
    static let softGreen = Color(hex: 0xDDE9E1)
    static let ink = Color(hex: 0x25332D)
    static let muted = Color(hex: 0x6F7D74)
    static let ochre = Color(hex: 0xC18D4D)
    static let expense = Color(hex: 0xC76547)
    static let line = Color(hex: 0xFFFFFF, alpha: 0.64)
}

struct GlassBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: 0xF5F1E5), Color(hex: 0xDDEFE8), Color(hex: 0xE7EBF8)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(Color(hex: 0x78CFB0).opacity(0.55))
                .frame(width: 330, height: 330)
                .blur(radius: 78)
                .offset(x: 180, y: -300)
            Circle()
                .fill(Color(hex: 0xF4BFA2).opacity(0.56))
                .frame(width: 310, height: 310)
                .blur(radius: 82)
                .offset(x: -190, y: -80)
            Circle()
                .fill(Color(hex: 0xA6C2F3).opacity(0.48))
                .frame(width: 360, height: 360)
                .blur(radius: 90)
                .offset(x: 165, y: 370)
            Circle()
                .fill(Color(hex: 0xE6C988).opacity(0.45))
                .frame(width: 260, height: 260)
                .blur(radius: 76)
                .offset(x: -150, y: 470)
        }
        .ignoresSafeArea()
    }
}

extension View {
    /// Translucent frosted surface with a bright liquid-glass specular rim.
    func glassSurface(cornerRadius: CGFloat = 26, tint: Color = .clear, shadow: Bool = true) -> some View {
        self.background {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(tint)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.92), .white.opacity(0.20), .white.opacity(0.42)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.15
                        )
                }
                .shadow(color: Color(hex: 0x1D3A2E).opacity(shadow ? 0.11 : 0), radius: shadow ? 19 : 0, x: 0, y: shadow ? 10 : 0)
                .shadow(color: .white.opacity(0.50), radius: 1, x: 0, y: 0.5)
        }
    }

    func glassCapsule(tint: Color = .clear) -> some View {
        self.background(.ultraThinMaterial, in: Capsule())
            .background(Capsule().fill(tint))
            .overlay(Capsule().strokeBorder(
                LinearGradient(colors: [.white.opacity(0.95), .white.opacity(0.25)], startPoint: .topLeading, endPoint: .bottomTrailing),
                lineWidth: 1
            ))
    }
}

struct GlassPrimaryButtonStyle: ButtonStyle {
    var color: Color = LumaStyle.green
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .frame(minHeight: 54)
            .background {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(LinearGradient(colors: [color.opacity(0.96), color.opacity(0.78)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(.ultraThinMaterial).opacity(0.12)
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(LinearGradient(colors: [.white.opacity(0.65), .white.opacity(0.10)], startPoint: .top, endPoint: .bottom), lineWidth: 1)
                    }
                    .shadow(color: color.opacity(0.25), radius: 13, x: 0, y: 7)
            }
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.13), value: configuration.isPressed)
    }
}

struct CategoryBadge: View {
    let category: ExpenseCategory
    var size: CGFloat = 44
    var body: some View {
        ZStack {
            Circle().fill(category.color.opacity(0.15))
            Circle().strokeBorder(category.color.opacity(0.23), lineWidth: 0.9)
            Text(category.glyph)
                .font(.system(size: size * 0.37, weight: .bold, design: .rounded))
                .foregroundStyle(category.color)
        }
        .frame(width: size, height: size)
    }
}

enum QingheDateFormat {
    static let chinese: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.calendar = LedgerCalendar.current
        f.dateFormat = "M月d日 EEEE"
        return f
    }()

    static func fullChinese(_ date: Date) -> String {
        let year = LedgerCalendar.current.component(.year, from: date)
        return "\(year)年\(chinese.string(from: date))"
    }

    static func weekday(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.calendar = LedgerCalendar.current
        f.dateFormat = "EEEE"
        return f.string(from: date)
    }

    static func dayHeader(_ date: Date, today: Date = Date()) -> String {
        let calendar = LedgerCalendar.current
        if calendar.isDate(date, inSameDayAs: today) { return "今天" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: today), calendar.isDate(date, inSameDayAs: yesterday) { return "昨天" }
        return "\(calendar.component(.month, from: date))月\(calendar.component(.day, from: date))日"
    }
}

func periodTitle(_ summary: PeriodSummary) -> String {
    let calendar = LedgerCalendar.current
    let s = summary.start
    let e = summary.end
    let sy = calendar.component(.year, from: s)
    let sm = calendar.component(.month, from: s)
    let sd = calendar.component(.day, from: s)
    let ey = calendar.component(.year, from: e)
    let em = calendar.component(.month, from: e)
    let ed = calendar.component(.day, from: e)
    switch summary.period {
    case .week:
        if sy == ey { return "\(sy)年\(sm)月\(sd)日 – \(em)月\(ed)日" }
        return "\(sy)年\(sm)月\(sd)日 – \(ey)年\(em)月\(ed)日"
    case .month: return "\(sy)年\(sm)月"
    }
}

struct SpendingBarChart: View {
    let values: [Int]
    let labels: [String]
    var body: some View {
        let maxValue = max(values.max() ?? 0, 1)
        let dense = values.count > 10
        VStack(spacing: 7) {
            GeometryReader { geo in
                let spacing: CGFloat = dense ? 2 : 8
                let count = max(values.count, 1)
                let width = max(1, (geo.size.width - spacing * CGFloat(count - 1)) / CGFloat(count))
                HStack(alignment: .bottom, spacing: spacing) {
                    ForEach(values.indices, id: \.self) { index in
                        let value = values[index]
                        let fraction = CGFloat(value) / CGFloat(maxValue)
                        let barHeight: CGFloat = value == 0 ? 3 : max(7, (geo.size.height - 5) * fraction)
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(value == 0 ? Color.black.opacity(0.08) : (value == maxValue ? LumaStyle.ochre : LumaStyle.green.opacity(0.52)))
                            .frame(width: dense ? width * 0.58 : width * 0.48, height: barHeight)
                            .frame(width: width, alignment: .center)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
            .frame(height: 132)
            HStack(spacing: dense ? 0 : 8) {
                ForEach(labels.indices, id: \.self) { index in
                    Text(labels[index])
                        .font(.system(size: dense ? 9 : 11, weight: .medium))
                        .foregroundStyle(LumaStyle.muted)
                        .frame(maxWidth: .infinity)
                        .lineLimit(1)
                }
            }
        }
    }
}
