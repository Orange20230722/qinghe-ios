import SwiftUI
import PhotosUI

private struct DayGroup: Identifiable {
    let date: Date
    let entries: [LedgerEntry]
    var id: Date { date }
}

struct HomeView: View {
    @EnvironmentObject var store: LedgerStore
    @Binding var selectedPhoto: PhotosPickerItem?
    let onCamera: () -> Void
    @State private var selectedCategory: ExpenseCategory?

    private let calendar = LedgerCalendar.current

    var body: some View {
        let now = Date()
        let month = LedgerStats.summarize(store.entries, period: .month, anchor: now, calendar: calendar)
        let todayTotal = LedgerStats.totalOn(store.entries, date: now, calendar: calendar)
        let filtered = selectedCategory == nil ? store.entries : store.entries.filter { $0.category == selectedCategory }
        let grouped = Dictionary(grouping: filtered, by: { calendar.startOfDay(for: $0.date) })
            .map { DayGroup(date: $0.key, entries: $0.value.sorted { $0.createdAt > $1.createdAt }) }
            .sorted { $0.date > $1.date }
        let available = Array(Set(store.entries.map { $0.category })).sorted { $0.rawValue < $1.rawValue }

        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                header(now: now)
                monthlyCard(month, todayTotal: todayTotal, now: now)
                    .padding(.top, 18)
                quickActions
                    .padding(.top, 18)
                if !store.entries.isEmpty {
                    categoryFilter(available: available)
                        .padding(.top, 24)
                }
                HStack {
                    Text(selectedCategory == nil ? "每日明细" : "\(selectedCategory!.label)明细")
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(LumaStyle.ink)
                    Spacer()
                    if !store.entries.isEmpty {
                        Text("\(filtered.count) 笔").font(.system(size: 12, weight: .medium)).foregroundStyle(LumaStyle.muted)
                    }
                }
                .padding(.top, 24)
                .padding(.bottom, 4)

                if store.entries.isEmpty {
                    emptyLedger
                } else if filtered.isEmpty {
                    Text("这个分类还没有账目")
                        .font(.system(size: 14))
                        .foregroundStyle(LumaStyle.muted)
                        .padding(.top, 34)
                        .padding(.bottom, 20)
                } else {
                    ForEach(grouped) { group in
                        dayHeader(group)
                        ForEach(group.entries) { entry in
                            Button { store.openForEditing(entry) } label: { EntryRow(entry: entry) }
                                .buttonStyle(.plain)
                                .padding(.bottom, 9)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 26)
        }
    }

    private func header(now: Date) -> some View {
        HStack(spacing: 11) {
            ZStack {
                Circle().fill(LinearGradient(colors: [Color(hex: 0x3D7562), LumaStyle.green], startPoint: .topLeading, endPoint: .bottomTrailing))
                Text("禾").font(.system(size: 19, weight: .bold, design: .rounded)).foregroundStyle(Color(hex: 0xFFF4DB))
            }
            .frame(width: 39, height: 39)
            .shadow(color: LumaStyle.green.opacity(0.25), radius: 8, x: 0, y: 4)
            VStack(alignment: .leading, spacing: 2) {
                Text("青禾账本")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(LumaStyle.ink)
                Text(QingheDateFormat.fullChinese(now))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(LumaStyle.muted)
            }
            Spacer()
            Label("仅本机", systemImage: "checkmark.shield.fill")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(LumaStyle.green)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .glassCapsule(tint: Color.white.opacity(0.20))
        }
        .padding(.top, 2)
    }

    private func monthlyCard(_ month: PeriodSummary, todayTotal: Int, now: Date) -> some View {
        let monthNumber = calendar.component(.month, from: now)
        return ZStack {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x1F4B3C), Color(hex: 0x3B705D), Color(hex: 0x68917A)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            GeometryReader { geo in
                Circle().fill(.white.opacity(0.07)).frame(width: geo.size.width * 0.62).offset(x: geo.size.width * 0.72, y: -geo.size.height * 0.54)
                Circle().fill(Color(hex: 0xE5BE79).opacity(0.11)).frame(width: geo.size.width * 0.45).offset(x: geo.size.width * 0.64, y: geo.size.height * 0.58)
                Circle().fill(.white.opacity(0.055)).frame(width: geo.size.width * 0.40).offset(x: -geo.size.width * 0.1, y: geo.size.height * 0.55)
            }
            .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
            VStack(alignment: .leading, spacing: 0) {
                Text("\(monthNumber)月支出")
                    .font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.76))
                Text(Money.formatYuan(month.totalCents))
                    .font(.system(size: 39, weight: .semibold, design: .serif))
                    .foregroundStyle(Color(hex: 0xFFF8E8))
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                    .padding(.top, 2)
                Rectangle().fill(.white.opacity(0.16)).frame(height: 1).padding(.vertical, 13)
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("今日支出").font(.system(size: 12)).foregroundStyle(.white.opacity(0.64))
                        Text(Money.formatYuan(todayTotal)).font(.system(size: 17, weight: .semibold, design: .rounded)).foregroundStyle(Color(hex: 0xFFF0D1))
                    }
                    Rectangle().fill(.white.opacity(0.16)).frame(width: 1, height: 32).padding(.horizontal, 18)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("本月记录").font(.system(size: 12)).foregroundStyle(.white.opacity(0.64))
                        Text("\(month.count) 笔").font(.system(size: 17, weight: .semibold, design: .rounded)).foregroundStyle(Color(hex: 0xFFF0D1))
                    }
                    Spacer()
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 19)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .strokeBorder(LinearGradient(colors: [.white.opacity(0.46), .white.opacity(0.06), .white.opacity(0.16)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
        }
        .shadow(color: LumaStyle.deepGreen.opacity(0.24), radius: 22, x: 0, y: 13)
    }

    private var quickActions: some View {
        VStack(spacing: 10) {
            Button(action: onCamera) {
                HStack(spacing: 9) {
                    Image(systemName: "camera.fill").font(.system(size: 20, weight: .semibold))
                    Text("拍小票，自动记一笔")
                    Spacer()
                    Text("离线识别")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(Color(hex: 0xFFF1D7))
                        .padding(.horizontal, 8).padding(.vertical, 5)
                        .glassCapsule(tint: .white.opacity(0.11))
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(GlassPrimaryButtonStyle())
            HStack(spacing: 10) {
                PhotosPicker(selection: $selectedPhoto, matching: .images, photoLibrary: .shared()) {
                    SecondaryActionLabel(title: "相册识别", icon: "photo.on.rectangle.angled")
                }
                .buttonStyle(.plain)
                Button { store.openManualDraft() } label: {
                    SecondaryActionLabel(title: "手动记一笔", icon: "square.and.pencil")
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func categoryFilter(available: [ExpenseCategory]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("按类型查看").font(.system(size: 18, weight: .bold, design: .rounded)).foregroundStyle(LumaStyle.ink)
                Spacer()
                Text("\(store.entries.count) 笔账目").font(.system(size: 12)).foregroundStyle(LumaStyle.muted)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    CategoryChip(title: "全部", color: LumaStyle.green, selected: selectedCategory == nil) { selectedCategory = nil }
                    ForEach(available) { category in
                        CategoryChip(title: category.label, color: category.color, selected: selectedCategory == category) { selectedCategory = category }
                    }
                }
            }
        }
    }

    private func dayHeader(_ group: DayGroup) -> some View {
        HStack(spacing: 7) {
            Text(QingheDateFormat.dayHeader(group.date))
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(LumaStyle.ink)
            Text(QingheDateFormat.weekday(group.date)).font(.system(size: 12)).foregroundStyle(LumaStyle.muted)
            Spacer()
            Text("支出 \(Money.formatYuan(group.entries.reduce(0) { $0 + $1.amountCents }))")
                .font(.system(size: 12)).foregroundStyle(LumaStyle.muted)
        }
        .padding(.horizontal, 3)
        .padding(.top, 15)
        .padding(.bottom, 8)
    }

    private var emptyLedger: some View {
        VStack(spacing: 0) {
            ZStack {
                Circle().fill(.white.opacity(0.30)).frame(width: 94, height: 94)
                Circle().strokeBorder(.white.opacity(0.7), lineWidth: 1).frame(width: 94, height: 94)
                Image(systemName: "list.bullet.rectangle.portrait.fill")
                    .font(.system(size: 40, weight: .medium))
                    .foregroundStyle(LumaStyle.green.opacity(0.72))
            }
            .padding(.top, 27)
            Text("还没有记账")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                .foregroundStyle(LumaStyle.ink)
                .padding(.top, 16)
            Text("拍一张小票，或手动记下第一笔")
                .font(.system(size: 13))
                .foregroundStyle(LumaStyle.muted)
                .padding(.top, 5)
            Button { store.openManualDraft() } label: {
                Text("手动记一笔")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(LumaStyle.green)
                    .padding(.horizontal, 17)
                    .padding(.vertical, 9)
                    .glassCapsule(tint: Color.white.opacity(0.20))
            }
            .buttonStyle(.plain)
            .padding(.top, 15)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 24)
    }
}

private struct SecondaryActionLabel: View {
    let title: String
    let icon: String
    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: icon).font(.system(size: 17, weight: .semibold)).foregroundStyle(LumaStyle.green)
            Text(title).font(.system(size: 14, weight: .semibold, design: .rounded)).foregroundStyle(LumaStyle.ink)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 49)
        .glassSurface(cornerRadius: 18, tint: Color.white.opacity(0.04))
    }
}

struct CategoryChip: View {
    let title: String
    let color: Color
    let selected: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: selected ? .semibold : .regular, design: .rounded))
                .foregroundStyle(selected ? Color.white : LumaStyle.muted)
                .padding(.horizontal, 15)
                .padding(.vertical, 8)
                .background {
                    if selected {
                        Capsule().fill(LinearGradient(colors: [color, color.opacity(0.78)], startPoint: .top, endPoint: .bottom))
                            .shadow(color: color.opacity(0.25), radius: 5, x: 0, y: 3)
                    } else {
                        Capsule().fill(.ultraThinMaterial)
                            .overlay(Capsule().strokeBorder(.white.opacity(0.65), lineWidth: 0.8))
                    }
                }
        }
        .buttonStyle(.plain)
    }
}

private struct EntryRow: View {
    let entry: LedgerEntry
    var body: some View {
        HStack(spacing: 12) {
            CategoryBadge(category: entry.category, size: 43)
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.note.isEmpty ? entry.category.label : entry.note)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(LumaStyle.ink).lineLimit(1)
                Text(entry.category.label + (entry.receiptPath != nil ? " · 已存票据" : ""))
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(LumaStyle.muted)
            }
            Spacer(minLength: 8)
            Text("-\(Money.formatYuan(entry.amountCents))")
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(LumaStyle.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassSurface(cornerRadius: 20, tint: Color.white.opacity(0.03))
    }
}

struct StatsView: View {
    @EnvironmentObject var store: LedgerStore
    @State private var period: StatsPeriod = .month
    @State private var anchor: Date = LedgerStats.normalizeAnchor(.month, Date())

    var body: some View {
        let summary = LedgerStats.summarize(store.entries, period: period, anchor: anchor)
        let today = Date()
        let canNext = LedgerStats.canGoNext(period, anchor: anchor, today: today)
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                Text("统计")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(LumaStyle.ink)
                Text("看见每一笔花销的去处")
                    .font(.system(size: 13))
                    .foregroundStyle(LumaStyle.muted)
                    .padding(.top, 3)
                periodSelector.padding(.top, 19)
                periodNavigator(summary, canNext: canNext).padding(.top, 16)
                summaryCard(summary).padding(.top, 13)
                if summary.count == 0 {
                    VStack(spacing: 10) {
                        Image(systemName: "list.bullet.rectangle.portrait")
                            .font(.system(size: 39)).foregroundStyle(LumaStyle.green.opacity(0.28))
                        Text(period == .week ? "这一周还没有支出" : "这个月还没有支出")
                            .font(.system(size: 14)).foregroundStyle(LumaStyle.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 34)
                    .glassSurface(cornerRadius: 24)
                    .padding(.top, 17)
                } else {
                    chartCard(summary).padding(.top, 16)
                    HStack {
                        Text("分类支出").font(.system(size: 18, weight: .bold, design: .rounded)).foregroundStyle(LumaStyle.ink)
                        Spacer()
                        Text("按花费类型整理").font(.system(size: 12)).foregroundStyle(LumaStyle.muted)
                    }
                    .padding(.top, 24)
                    .padding(.bottom, 10)
                    ForEach(summary.categories) { item in
                        CategorySpendRow(item: item, total: summary.totalCents).padding(.bottom, 9)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 28)
        }
    }

    private var periodSelector: some View {
        HStack(spacing: 0) {
            ForEach(StatsPeriod.allCases) { item in
                let selected = item == period
                Button {
                    guard !selected else { return }
                    period = item
                    anchor = LedgerStats.normalizeAnchor(item, Date())
                } label: {
                    Text(item == .week ? "本周" : "本月")
                        .font(.system(size: 14, weight: selected ? .bold : .regular, design: .rounded))
                        .foregroundStyle(selected ? LumaStyle.green : LumaStyle.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background {
                            if selected {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Color.white.opacity(0.70))
                                    .shadow(color: .black.opacity(0.06), radius: 4, x: 0, y: 2)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .glassSurface(cornerRadius: 18, tint: Color.black.opacity(0.035), shadow: false)
    }

    private func periodNavigator(_ summary: PeriodSummary, canNext: Bool) -> some View {
        HStack {
            Button { anchor = LedgerStats.shift(period, anchor, by: -1) } label: {
                Image(systemName: "chevron.left").font(.system(size: 16, weight: .bold)).foregroundStyle(LumaStyle.green)
                    .frame(width: 36, height: 36).glassCapsule(tint: Color.white.opacity(0.10))
            }.buttonStyle(.plain)
            Spacer()
            Text(periodTitle(summary))
                .font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundStyle(LumaStyle.ink)
            Spacer()
            Button {
                if canNext { anchor = LedgerStats.shift(period, anchor, by: 1) }
            } label: {
                Image(systemName: "chevron.right").font(.system(size: 16, weight: .bold))
                    .foregroundStyle(canNext ? LumaStyle.green : LumaStyle.muted.opacity(0.35))
                    .frame(width: 36, height: 36).glassCapsule(tint: Color.white.opacity(0.10))
            }
            .buttonStyle(.plain)
            .disabled(!canNext)
        }
    }

    private func summaryCard(_ summary: PeriodSummary) -> some View {
        let avg = summary.dailyTotals.isEmpty ? 0 : summary.totalCents / summary.dailyTotals.count
        return ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0x245040), Color(hex: 0x4D806B)], startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle().fill(.white.opacity(0.07)).frame(width: 220, height: 220).offset(x: 170, y: -130)
            VStack(alignment: .leading, spacing: 0) {
                Text(summary.period.headerTitle).font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.74))
                Text(Money.formatYuan(summary.totalCents))
                    .font(.system(size: 38, weight: .semibold, design: .serif))
                    .foregroundStyle(Color(hex: 0xFFF7E5)).minimumScaleFactor(0.65).lineLimit(1).padding(.top, 2)
                HStack(spacing: 12) {
                    Text("共 \(summary.count) 笔")
                    Circle().fill(.white.opacity(0.42)).frame(width: 3, height: 3)
                    Text("日均 \(Money.formatYuan(avg))")
                }
                .font(.system(size: 12, weight: .medium)).foregroundStyle(.white.opacity(0.74)).padding(.top, 8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 21).padding(.vertical, 19)
        }
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous)
            .strokeBorder(LinearGradient(colors: [.white.opacity(0.44), .white.opacity(0.06)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))
        .shadow(color: LumaStyle.deepGreen.opacity(0.20), radius: 20, x: 0, y: 11)
    }

    private func chartCard(_ summary: PeriodSummary) -> some View {
        let labels: [String]
        if summary.period == .week {
            labels = ["一", "二", "三", "四", "五", "六", "日"]
        } else {
            labels = summary.dailyTotals.indices.map { index in
                (index == 0 || index % 5 == 0 || index == summary.dailyTotals.count - 1) ? "\(index + 1)" : ""
            }
        }
        return VStack(spacing: 0) {
            HStack {
                Text("每日花费").font(.system(size: 16, weight: .bold, design: .rounded)).foregroundStyle(LumaStyle.ink)
                Spacer()
                if let highest = summary.dailyTotals.max(), highest > 0 {
                    Text("单日最高 \(Money.formatYuan(highest))").font(.system(size: 11)).foregroundStyle(LumaStyle.muted)
                }
            }
            SpendingBarChart(values: summary.dailyTotals, labels: labels).padding(.top, 17)
        }
        .padding(.horizontal, 17).padding(.vertical, 17)
        .glassSurface(cornerRadius: 24, tint: Color.white.opacity(0.04))
    }
}

private struct CategorySpendRow: View {
    let item: CategorySpend
    let total: Int
    var body: some View {
        let fraction = total > 0 ? Double(item.totalCents) / Double(total) : 0
        HStack(spacing: 12) {
            CategoryBadge(category: item.category, size: 42)
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    Text(item.category.label).font(.system(size: 14, weight: .semibold, design: .rounded)).foregroundStyle(LumaStyle.ink)
                    Text("\(item.count) 笔").font(.system(size: 11)).foregroundStyle(LumaStyle.muted)
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.black.opacity(0.07))
                        Capsule().fill(item.category.color.opacity(0.82))
                            .frame(width: max(6, geo.size.width * CGFloat(fraction)))
                    }
                }
                .frame(height: 5)
            }
            VStack(alignment: .trailing, spacing: 3) {
                Text(Money.formatYuan(item.totalCents)).font(.system(size: 14, weight: .semibold, design: .rounded)).foregroundStyle(LumaStyle.ink)
                Text("\(Int((fraction * 100).rounded()))%").font(.system(size: 11)).foregroundStyle(LumaStyle.muted)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 13)
        .glassSurface(cornerRadius: 20, tint: Color.white.opacity(0.03))
    }
}
