import Foundation
import UIKit
import PDFKit

/// Handles importing PDFs/images and exporting crisp multi-page annotated PDFs, PNGs, and Markdown.
final class PDFDocumentService {
    static let shared = PDFDocumentService()
    private init() {}

    var pdfsDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dir = docs.appendingPathComponent("VellumLibrary/PDFs", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    var imagesDirectory: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dir = docs.appendingPathComponent("VellumLibrary/Images", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    var exportsDirectory: URL {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("VellumExports", isDirectory: true)
        try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        return tmp
    }

    // MARK: - Import PDF

    func importPDF(from sourceURL: URL, title: String? = nil) -> (filename: String, pageCount: Int, title: String)? {
        let didAccess = sourceURL.startAccessingSecurityScopedResource()
        defer { if didAccess { sourceURL.stopAccessingSecurityScopedResource() } }

        let filename = "\(UUID().uuidString).pdf"
        let destURL = pdfsDirectory.appendingPathComponent(filename)
        do {
            try FileManager.default.copyItem(at: sourceURL, to: destURL)
        } catch {
            return nil
        }

        guard let doc = PDFDocument(url: destURL), doc.pageCount > 0 else {
            try? FileManager.default.removeItem(at: destURL)
            return nil
        }
        let docTitle = title ?? sourceURL.deletingPathExtension().lastPathComponent
        return (filename, doc.pageCount, docTitle)
    }

    func renderPDFPage(filename: String, pageIndex: Int, targetSize: CGSize) -> UIImage? {
        let fileURL = pdfsDirectory.appendingPathComponent(filename)
        guard let doc = PDFDocument(url: fileURL),
              let page = doc.page(at: pageIndex) else { return nil }
        let pageRect = page.bounds(for: .mediaBox)
        let scale = min(targetSize.width / max(1, pageRect.width), targetSize.height / max(1, pageRect.height))
        let renderSize = CGSize(width: pageRect.width * scale, height: pageRect.height * scale)

        let renderer = UIGraphicsImageRenderer(size: renderSize)
        return renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: renderSize))
            ctx.cgContext.translateBy(x: 0, y: renderSize.height)
            ctx.cgContext.scaleBy(x: scale, y: -scale)
            page.draw(with: .mediaBox, to: ctx.cgContext)
        }
    }

    func saveImportedImage(_ image: UIImage) -> String? {
        let filename = "\(UUID().uuidString).png"
        let url = imagesDirectory.appendingPathComponent(filename)
        guard let data = image.jpegData(compressionQuality: 0.9) else { return nil }
        do {
            try data.write(to: url, options: .atomic)
            return filename
        } catch {
            return nil
        }
    }

    func loadImage(filename: String) -> UIImage? {
        let url = imagesDirectory.appendingPathComponent(filename)
        return UIImage(contentsOfFile: url.path)
    }

    // MARK: - Export Annotated PDF

    func exportNotebookAsPDF(notebook: Notebook) -> URL? {
        let pageSize = notebook.orientation.logicalSize
        let safeName = notebook.title.replacingOccurrences(of: "/", with: "-").trimmingCharacters(in: .whitespacesAndNewlines)
        let outputURL = exportsDirectory.appendingPathComponent("\(safeName.isEmpty ? "VellumNote" : safeName).pdf")

        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize))
        do {
            try renderer.writePDF(to: outputURL) { ctx in
                for page in notebook.pages.sorted(by: { $0.index < $1.index }) {
                    ctx.beginPage()
                    drawCompositePage(page: page, size: pageSize, in: ctx.cgContext)
                }
            }
            return outputURL
        } catch {
            return nil
        }
    }

    func exportPageAsPNG(page: NotePage, orientation: PageOrientation, scale: CGFloat = 2.0) -> URL? {
        let pageSize = orientation.logicalSize
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: pageSize, format: format)
        let image = renderer.image { ctx in
            drawCompositePage(page: page, size: pageSize, in: ctx.cgContext)
        }
        let url = exportsDirectory.appendingPathComponent("Vellum-Page-\(page.index + 1).png")
        guard let data = image.pngData() else { return nil }
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    func exportNotebookAsMarkdown(notebook: Notebook) -> URL? {
        var md = "# \(notebook.title)\n\n"
        if !notebook.subtitle.isEmpty {
            md += "*\(notebook.subtitle)*\n\n"
        }
        for page in notebook.pages.sorted(by: { $0.index < $1.index }) {
            md += "---\n\n## Page \(page.index + 1) · \(page.template.displayName)\n\n"
            for box in page.textBoxes {
                md += "\(box.text)\n\n"
            }
            if !page.ocrText.isEmpty {
                md += "### Handwritten Text (OCR)\n\n\(page.ocrText)\n\n"
            }
            if !page.comments.isEmpty {
                md += "### Comments\n\n"
                for c in page.comments {
                    md += "- \(c.text)\n"
                }
                md += "\n"
            }
        }
        if !notebook.recordings.isEmpty {
            md += "---\n\n## Audio Transcripts\n\n"
            for rec in notebook.recordings {
                md += "### \(rec.title)\n\n"
                for seg in rec.transcript {
                    let mins = Int(seg.timestamp) / 60
                    let secs = Int(seg.timestamp) % 60
                    md += "- `[\(String(format: "%02d:%02d", mins, secs))]` \(seg.text)\n"
                }
                md += "\n"
            }
        }
        let safeName = notebook.title.replacingOccurrences(of: "/", with: "-")
        let url = exportsDirectory.appendingPathComponent("\(safeName.isEmpty ? "VellumNote" : safeName).md")
        do {
            try md.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    func drawCompositePage(page: NotePage, size: CGSize, in context: CGContext) {
        let rect = CGRect(origin: .zero, size: size)
        // 1. Paper tone & template
        PaperTemplateRenderer.draw(template: page.template, tone: page.paperTone, in: context, rect: rect)

        // 2. PDF background if imported
        if let pdfFile = page.pdfFilename, let pdfIdx = page.pdfPageIndex,
           let pdfImg = renderPDFPage(filename: pdfFile, pageIndex: pdfIdx, targetSize: size) {
            let aspect = min(size.width / pdfImg.size.width, size.height / pdfImg.size.height)
            let drawW = pdfImg.size.width * aspect
            let drawH = pdfImg.size.height * aspect
            let drawRect = CGRect(x: (size.width - drawW) / 2, y: (size.height - drawH) / 2, width: drawW, height: drawH)
            pdfImg.draw(in: drawRect)
        }

        // 3. Embedded images
        for item in page.images {
            if let img = loadImage(filename: item.filename) {
                context.saveGState()
                let center = CGPoint(x: item.x + item.width / 2, y: item.y + item.height / 2)
                context.translateBy(x: center.x, y: center.y)
                context.rotate(by: CGFloat(item.rotationDegrees) * .pi / 180)
                img.draw(in: CGRect(x: -item.width / 2, y: -item.height / 2, width: item.width, height: item.height))
                context.restoreGState()
            }
        }

        // 4. Visible ink layers in order
        let visibleLayers = page.layers.filter(\.isVisible).sorted(by: { $0.order < $1.order })
        for layer in visibleLayers {
            let layerStrokes = page.strokes.filter { $0.layerID == layer.id }
            context.saveGState()
            context.setAlpha(CGFloat(layer.opacity))
            for stroke in layerStrokes where stroke.brush.isHighlighter {
                InkRenderer.draw(stroke: stroke, in: context)
            }
            for stroke in layerStrokes where !stroke.brush.isHighlighter {
                InkRenderer.draw(stroke: stroke, in: context)
            }
            context.restoreGState()
        }

        // 5. Text boxes
        for box in page.textBoxes {
            let boxRect = CGRect(x: box.x, y: box.y, width: box.width, height: 1000)
            let font: UIFont
            if box.useSerif {
                let desc = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .body).withDesign(.serif) ?? UIFont.systemFont(ofSize: box.fontSize).fontDescriptor
                font = UIFont(descriptor: desc, size: box.fontSize)
            } else {
                font = box.isBold ? .boldSystemFont(ofSize: box.fontSize) : .systemFont(ofSize: box.fontSize)
            }
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: UIColor(hexString: box.colorHex)
            ]
            if let bg = box.backgroundHex {
                let measured = (box.text as NSString).boundingRect(with: CGSize(width: box.width - 12, height: 900), options: .usesLineFragmentOrigin, attributes: attrs, context: nil)
                context.saveGState()
                UIColor(hexString: bg, alpha: 0.85).setFill()
                UIBezierPath(roundedRect: CGRect(x: box.x - 6, y: box.y - 4, width: measured.width + 18, height: measured.height + 12), cornerRadius: 6).fill()
                context.restoreGState()
            }
            (box.text as NSString).draw(in: boxRect, withAttributes: attrs)
        }

        // 6. Stickers & stamps
        for sticker in page.stickers {
            context.saveGState()
            context.translateBy(x: sticker.x, y: sticker.y)
            context.rotate(by: CGFloat(sticker.rotationDegrees) * .pi / 180)
            context.scaleBy(x: sticker.scale, y: sticker.scale)
            let fontSize: CGFloat = sticker.isStamp ? 16 : 42
            let attrs: [NSAttributedString.Key: Any] = [
                .font: sticker.isStamp ? UIFont.boldSystemFont(ofSize: fontSize) : UIFont.systemFont(ofSize: fontSize),
                .foregroundColor: UIColor(hexString: sticker.colorHex)
            ]
            let size = (sticker.content as NSString).size(withAttributes: attrs)
            if sticker.isStamp {
                let padRect = CGRect(x: -size.width / 2 - 10, y: -size.height / 2 - 5, width: size.width + 20, height: size.height + 10)
                let path = UIBezierPath(roundedRect: padRect, cornerRadius: 6)
                UIColor(hexString: sticker.colorHex).setStroke()
                path.lineWidth = 2.0
                path.stroke()
            }
            (sticker.content as NSString).draw(at: CGPoint(x: -size.width / 2, y: -size.height / 2), withAttributes: attrs)
            context.restoreGState()
        }
    }
}
