import Foundation
import UIKit
import Vision

/// On-device handwriting & printed text OCR service powered by Apple's Vision framework.
final class HandwritingOCRService {
    static let shared = HandwritingOCRService()

    private init() {}

    func recognizeText(in image: UIImage, languages: [String] = ["en-US"]) async -> String {
        guard let cgImage = image.cgImage else { return "" }
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let request = VNRecognizeTextRequest { request, error in
                    guard error == nil,
                          let observations = request.results as? [VNRecognizedTextObservation] else {
                        continuation.resume(returning: "")
                        return
                    }
                    let lines = observations.compactMap { obs in
                        obs.topCandidates(1).first?.string
                    }
                    continuation.resume(returning: lines.joined(separator: "\n"))
                }
                request.recognitionLevel = .accurate
                request.usesLanguageCorrection = true
                request.recognitionLanguages = languages

                let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(returning: "")
                }
            }
        }
    }

    /// Renders a subset of strokes (e.g., from Lasso selection or a full page) and performs OCR.
    func recognizeText(from strokes: [InkStroke], pageSize: CGSize) async -> String {
        guard !strokes.isEmpty else { return "" }
        var unionRect = strokes[0].boundingBox
        for s in strokes.dropFirst() {
            unionRect = unionRect.union(s.boundingBox)
        }
        let padded = unionRect.insetBy(dx: -24, dy: -24)
        guard padded.width > 4, padded.height > 4 else { return "" }

        let renderScale: CGFloat = 2.0
        let renderer = UIGraphicsImageRenderer(size: padded.size, format: {
            let f = UIGraphicsImageRendererFormat()
            f.scale = renderScale
            f.opaque = true
            return f
        }())

        let img = renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: padded.size))
            ctx.cgContext.translateBy(x: -padded.minX, y: -padded.minY)
            for stroke in strokes where !stroke.brush.isHighlighter {
                // Force high-contrast dark ink for OCR accuracy
                var ocrStroke = stroke
                ocrStroke.colorHex = "#000000"
                ocrStroke.opacity = 1.0
                InkRenderer.draw(stroke: ocrStroke, in: ctx.cgContext)
            }
        }

        return await recognizeText(in: img)
    }

    func indexPage(_ page: NotePage, orientation: PageOrientation) async -> String {
        let baseText = page.textBoxes.map(\.text).joined(separator: " ")
        guard !page.strokes.isEmpty else { return baseText }
        let ocr = await recognizeText(from: page.strokes, pageSize: orientation.logicalSize)
        if baseText.isEmpty { return ocr }
        if ocr.isEmpty { return baseText }
        return baseText + "\n" + ocr
    }
}
