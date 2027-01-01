import Foundation
import UIKit

enum RecognitionPhase: Equatable {
    case idle
    case processing(preview: String?)
    case error(preview: String?, message: String)
}

@MainActor
final class LedgerStore: ObservableObject {
    @Published private(set) var entries: [LedgerEntry] = []
    @Published var draft: EntryDraft?
    @Published var recognition: RecognitionPhase = .idle
    @Published var toastMessage: String?

    private let fileManager = FileManager.default
    let supportDirectory: URL
    let receiptsDirectory: URL
    private let ledgerURL: URL

    init() {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        let support = base.appendingPathComponent("QingheLedger", isDirectory: true)
        let receipts = support.appendingPathComponent("receipts", isDirectory: true)
        try? fileManager.createDirectory(at: receipts, withIntermediateDirectories: true)
        supportDirectory = support
        receiptsDirectory = receipts
        ledgerURL = support.appendingPathComponent("ledger.json")
        load()
    }

    func receiptURL(_ storedName: String?) -> URL? {
        guard let storedName, !storedName.isEmpty else { return nil }
        let url = receiptsDirectory.appendingPathComponent(storedName).standardizedFileURL
        guard url.path.hasPrefix(receiptsDirectory.standardizedFileURL.path + "/") else { return nil }
        return url
    }

    private func load() {
        guard let data = try? Data(contentsOf: ledgerURL),
              let decoded = try? JSONDecoder().decode([LedgerEntry].self, from: data) else {
            entries = []
            return
        }
        entries = decoded.sorted(by: Self.sortEntries)
    }

    private func persist() {
        do {
            let data = try JSONEncoder().encode(entries)
            try data.write(to: ledgerURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            showToast("保存失败，请检查设备存储空间")
        }
    }

    private static func sortEntries(_ a: LedgerEntry, _ b: LedgerEntry) -> Bool {
        if a.date != b.date { return a.date > b.date }
        return a.createdAt > b.createdAt
    }

    func save(_ entry: LedgerEntry) {
        var updated = entries
        if let index = updated.firstIndex(where: { $0.id == entry.id }) {
            updated[index] = entry
        } else {
            updated.append(entry)
        }
        updated.sort(by: Self.sortEntries)
        entries = updated
        persist()
        draft = nil
        showToast(entries.contains(where: { $0.id == entry.id }) ? "已保存 \(Money.formatYuan(entry.amountCents))" : "已保存")
    }

    func delete(_ entry: LedgerEntry) {
        entries.removeAll(where: { $0.id == entry.id })
        removeReceipt(entry.receiptPath)
        persist()
        draft = nil
        showToast("这笔账目已删除")
    }

    func openManualDraft() {
        draft = EntryDraft(
            entry: LedgerEntry(
                amountCents: 0,
                category: .other,
                date: LedgerCalendar.current.startOfDay(for: Date()),
                note: "",
                createdAt: Date(),
                receiptPath: nil
            ),
            rawText: nil,
            isNew: true
        )
    }

    func openForEditing(_ entry: LedgerEntry) {
        draft = EntryDraft(entry: entry, rawText: nil, isNew: false)
    }

    func cancelDraft() {
        if let current = draft, current.isNew { removeReceipt(current.entry.receiptPath) }
        draft = nil
    }

    func startRecognition(image: UIImage) {
        guard recognition == .idle else { return }
        let upright = image.normalizedUp()
        let name = "receipt_\(UUID().uuidString).jpg"
        let url = receiptsDirectory.appendingPathComponent(name)
        guard let data = upright.jpegData(compressionQuality: 0.9), (try? data.write(to: url, options: .atomic)) != nil else {
            showToast("照片保存失败，请重试")
            return
        }
        recognition = .processing(preview: name)
        runOCR(image: upright, receiptName: name)
    }

    func retryRecognition() {
        guard case .error(let preview, _) = recognition, let preview, let url = receiptURL(preview),
              let image = UIImage(contentsOfFile: url.path) else { return }
        recognition = .processing(preview: preview)
        runOCR(image: image.normalizedUp(), receiptName: preview)
    }

    private func runOCR(image: UIImage, receiptName: String) {
        Task {
            do {
                let text = try await Task.detached(priority: .userInitiated) {
                    try ReceiptOCR.recognize(image)
                }.value
                let parsed = ReceiptParser.parse(text, today: Date(), calendar: LedgerCalendar.current)
                recognition = .idle
                draft = EntryDraft(
                    entry: LedgerEntry(
                        amountCents: parsed.amountCents ?? 0,
                        category: parsed.category,
                        date: parsed.date ?? LedgerCalendar.current.startOfDay(for: Date()),
                        note: parsed.note,
                        createdAt: Date(),
                        receiptPath: receiptName
                    ),
                    rawText: text,
                    isNew: true
                )
            } catch {
                recognition = .error(preview: receiptName, message: "没有识别清楚，请重试或手动填写")
            }
        }
    }

    func useManualFallback() {
        guard case .error(let preview, _) = recognition else { return }
        recognition = .idle
        draft = EntryDraft(
            entry: LedgerEntry(
                amountCents: 0,
                category: .other,
                date: LedgerCalendar.current.startOfDay(for: Date()),
                note: "",
                createdAt: Date(),
                receiptPath: preview
            ),
            rawText: nil,
            isNew: true
        )
    }

    func cancelRecognition() {
        if case .error(let preview, _) = recognition { removeReceipt(preview) }
        if case .processing(let preview) = recognition { removeReceipt(preview) }
        recognition = .idle
    }

    private func removeReceipt(_ storedName: String?) {
        guard let url = receiptURL(storedName) else { return }
        try? fileManager.removeItem(at: url)
    }

    func showToast(_ text: String) {
        toastMessage = text
        Task {
            try? await Task.sleep(nanoseconds: 2_300_000_000)
            if toastMessage == text { toastMessage = nil }
        }
    }
}
