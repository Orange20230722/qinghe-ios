import SwiftUI
import UIKit

struct EntryEditorView: View {
    @EnvironmentObject private var store: LedgerStore
    let draft: EntryDraft

    @State private var amountText: String
    @State private var date: Date
    @State private var category: ExpenseCategory
    @State private var note: String
    @State private var error: String?
    @State private var showDatePicker = false
    @State private var showDelete = false
    @State private var showRaw = false

    init(draft: EntryDraft) {
        self.draft = draft
        _amountText = State(initialValue: draft.entry.amountCents > 0 ? Money.plainYuan(draft.entry.amountCents) : "")
        _date = State(initialValue: draft.entry.date)
        _category = State(initialValue: draft.entry.category)
        _note = State(initialValue: draft.entry.note)
    }

    var body: some View {
        ZStack {
            GlassBackdrop()
            VStack(spacing: 0) {
                header
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 0) {
                        if draft.rawText != nil { recognitionBanner }
                        if let path = draft.entry.receiptPath, let image = storedImage(path) {
                            Image(uiImage: image)
                                .resizable().scaledToFit()
                                .frame(maxWidth: .infinity, maxHeight: 220)
                                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.72), lineWidth: 1))
                                .shadow(color: LumaStyle.deepGreen.opacity(0.12), radius: 16, x: 0, y: 8)
                                .padding(.bottom, 18)
                        }
                        fieldTitle("金额")
                        amountField.padding(.top, 8)
                        if let error {
                            Text(error).font(.system(size: 12, weight: .medium)).foregroundStyle(LumaStyle.expense)
                                .padding(.leading, 6).padding(.top, 6)
                        }
                        Button { showDatePicker = true } label: { dateRow }
                            .buttonStyle(.plain)
                            .padding(.top, 16)
                        HStack {
                            Text("花销分类").font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(LumaStyle.ink)
                            Spacer()
                            Text(category.label).font(.system(size: 12, weight: .semibold)).foregroundStyle(category.color)
                        }
                        .padding(.top, 22)
                        categoryGrid.padding(.top, 10)
                        noteField.padding(.top, 20)
                        if let raw = draft.rawText {
                            rawTextCard(raw).padding(.top, 17)
                        }
                        Button {
                            guard let cents = Money.parsePositive(amountText) else {
                                error = "请输入正确金额（最多两位小数）"
                                return
                            }
                            error = nil
                            var entry = draft.entry
                            entry.amountCents = cents
                            entry.category = category
                            entry.date = LedgerCalendar.current.startOfDay(for: date)
                            entry.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
                            store.save(entry)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "checkmark").font(.system(size: 15, weight: .bold))
                                Text(draft.isNew ? "保存这笔" : "保存修改")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(GlassPrimaryButtonStyle())
                        .padding(.top, 25)
                        Text(draft.entry.receiptPath != nil ? "照片和账目只保存在这部手机上" : "账目只保存在这部手机上")
                            .font(.system(size: 11)).foregroundStyle(LumaStyle.muted)
                            .frame(maxWidth: .infinity).padding(.top, 10).padding(.bottom, 28)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                }
            }
        }
        .sheet(isPresented: $showDatePicker) { DatePickerSheet(date: $date) }
        .alert("删除这笔账目？", isPresented: $showDelete) {
            Button("删除", role: .destructive) { store.delete(draft.entry) }
            Button("取消", role: .cancel) {}
        } message: {
            Text("删除后无法恢复，已保存的票据照片也会一起移除。")
        }
    }

    private var header: some View {
        HStack(spacing: 4) {
            Button { store.cancelDraft() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .bold)).foregroundStyle(LumaStyle.ink)
                    .frame(width: 42, height: 42)
            }
            .buttonStyle(.plain)
            Text(draft.isNew ? "记一笔" : "编辑账目")
                .font(.system(size: 20, weight: .bold, design: .rounded)).foregroundStyle(LumaStyle.ink)
            Spacer()
            if !draft.isNew {
                Button { showDelete = true } label: {
                    Image(systemName: "trash").font(.system(size: 16, weight: .semibold)).foregroundStyle(LumaStyle.expense)
                        .frame(width: 42, height: 42)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 2)
    }

    private var recognitionBanner: some View {
        Text(draft.entry.amountCents > 0 ? "已在本机识别并预填，请核对后保存" : "已读取票据文字，金额没有认准，请手动补全")
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .foregroundStyle(draft.entry.amountCents > 0 ? LumaStyle.deepGreen : Color(hex: 0x80591F))
            .padding(.horizontal, 13).padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCapsule(tint: draft.entry.amountCents > 0 ? Color(hex: 0xDDF0E6).opacity(0.74) : Color(hex: 0xF8EAD0).opacity(0.78))
            .padding(.bottom, 12)
    }

    private func fieldTitle(_ title: String) -> some View {
        Text(title).font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(LumaStyle.muted).padding(.leading, 4)
    }

    private var amountField: some View {
        HStack(spacing: 8) {
            Text("¥").font(.system(size: 30, weight: .medium, design: .serif)).foregroundStyle(LumaStyle.green)
            TextField("0.00", text: $amountText)
                .font(.system(size: 35, weight: .semibold, design: .serif))
                .foregroundStyle(LumaStyle.ink)
                .tint(LumaStyle.ochre)
                .keyboardType(.decimalPad)
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
                .onChange(of: amountText) { newValue in
                    let cleaned = String(newValue.filter { $0.isNumber || $0 == "." || $0 == "," }.prefix(12))
                    if cleaned != newValue { amountText = cleaned }
                    error = nil
                }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 17).padding(.vertical, 14)
        .glassSurface(cornerRadius: 22, tint: Color.white.opacity(0.06), shadow: false)
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(error == nil ? Color.clear : LumaStyle.expense.opacity(0.6), lineWidth: 1))
    }

    private var dateRow: some View {
        HStack(spacing: 11) {
            ZStack {
                Circle().fill(LumaStyle.softGreen.opacity(0.78))
                Image(systemName: "calendar").font(.system(size: 17, weight: .semibold)).foregroundStyle(LumaStyle.green)
            }
            .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text("日期").font(.system(size: 11, weight: .medium)).foregroundStyle(LumaStyle.muted)
                Text(QingheDateFormat.fullChinese(date)).font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundStyle(LumaStyle.ink)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(LumaStyle.muted)
        }
        .padding(.horizontal, 15).padding(.vertical, 13)
        .glassSurface(cornerRadius: 21, tint: Color.white.opacity(0.05), shadow: false)
    }

    private var categoryGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
            ForEach(ExpenseCategory.allCases) { item in
                let selected = item == category
                Button { category = item } label: {
                    VStack(spacing: 2) {
                        Text(item.glyph).font(.system(size: 18, weight: .bold, design: .rounded)).foregroundStyle(item.color)
                        Text(item.label).font(.system(size: 11, weight: selected ? .semibold : .regular, design: .rounded))
                            .foregroundStyle(selected ? LumaStyle.ink : LumaStyle.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background {
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(selected ? item.color.opacity(0.17) : Color.white.opacity(0.20))
                            .overlay {
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(selected ? item.color.opacity(0.8) : Color.white.opacity(0.6), lineWidth: selected ? 1.4 : 0.8)
                            }
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var noteField: some View {
        HStack(spacing: 10) {
            Image(systemName: "text.alignleft").font(.system(size: 15, weight: .semibold)).foregroundStyle(LumaStyle.green)
            TextField("备注 / 商户，例如早餐、地铁、超市", text: $note)
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(LumaStyle.ink)
                .tint(LumaStyle.ochre)
                .onChange(of: note) { newValue in if newValue.count > 60 { note = String(newValue.prefix(60)) } }
            if !note.isEmpty {
                Button { note = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(LumaStyle.muted.opacity(0.65)) }
                    .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 15).padding(.vertical, 14)
        .glassSurface(cornerRadius: 20, tint: Color.white.opacity(0.05), shadow: false)
    }

    private func rawTextCard(_ raw: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { withAnimation(.easeInOut(duration: 0.18)) { showRaw.toggle() } } label: {
                HStack(spacing: 6) {
                    Image(systemName: "doc.text.magnifyingglass").font(.system(size: 14, weight: .semibold))
                    Text("识别原文").font(.system(size: 12, weight: .semibold, design: .rounded))
                    Spacer()
                    Text("本机 OCR · 仅供核对").font(.system(size: 10, weight: .medium)).foregroundStyle(LumaStyle.muted)
                    Image(systemName: showRaw ? "chevron.up" : "chevron.down").font(.system(size: 10, weight: .bold)).foregroundStyle(LumaStyle.muted)
                }
                .foregroundStyle(LumaStyle.ink)
            }
            .buttonStyle(.plain)
            if showRaw {
                Rectangle().fill(.white.opacity(0.55)).frame(height: 1).padding(.vertical, 9)
                ScrollView {
                    Text(raw.isEmpty ? "未识别到文字" : String(raw.prefix(1400)))
                        .font(.system(size: 11, weight: .regular, design: .monospaced))
                        .foregroundStyle(LumaStyle.muted).lineSpacing(4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 166)
            }
        }
        .padding(.horizontal, 15).padding(.vertical, 13)
        .glassSurface(cornerRadius: 19, tint: Color.white.opacity(0.025), shadow: false)
    }

    private func storedImage(_ name: String) -> UIImage? {
        guard let url = store.receiptURL(name) else { return nil }
        return UIImage(contentsOfFile: url.path)
    }
}

private struct DatePickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var date: Date
    var body: some View {
        ZStack {
            GlassBackdrop()
            VStack(spacing: 10) {
                HStack {
                    Text("选择日期").font(.system(size: 21, weight: .bold, design: .rounded)).foregroundStyle(LumaStyle.ink)
                    Spacer()
                    Button("完成") { dismiss() }
                        .font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundStyle(LumaStyle.green)
                }
                .padding(.horizontal, 22).padding(.top, 22)
                DatePicker("", selection: $date, displayedComponents: [.date])
                    .datePickerStyle(.graphical)
                    .tint(LumaStyle.green)
                    .environment(\.locale, Locale(identifier: "zh_CN"))
                    .padding(.horizontal, 10)
                Spacer(minLength: 0)
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
