import Foundation
import UIKit
import Vision
import ImageIO

enum ReceiptOCRError: Error, LocalizedError {
    case missingImage
    case noText

    var errorDescription: String? {
        switch self {
        case .missingImage: return "照片无法读取"
        case .noText: return "没有读到可识别的文字"
        }
    }
}

/// Apple Vision on-device Chinese OCR. No API key, no network, no bundled third-party model.
enum ReceiptOCR {
    static func recognize(_ image: UIImage) throws -> String {
        guard let cgImage = image.cgImage else { throw ReceiptOCRError.missingImage }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["zh-Hans", "en-US"]
        request.usesLanguageCorrection = true
        let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
        try handler.perform([request])
        let observations = (request.results ?? []).sorted { a, b in
            if abs(a.boundingBox.midY - b.boundingBox.midY) > 0.015 {
                return a.boundingBox.midY > b.boundingBox.midY
            }
            return a.boundingBox.minX < b.boundingBox.minX
        }
        let lines = observations.compactMap { $0.topCandidates(1).first?.string }
        guard !lines.isEmpty else { throw ReceiptOCRError.noText }
        return lines.joined(separator: "\n")
    }
}

extension UIImage {
    /// Bake EXIF orientation into pixels so Vision and saved JPEGs agree on direction.
    func normalizedUp() -> UIImage {
        if imageOrientation == .up { return self }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
    }
}
