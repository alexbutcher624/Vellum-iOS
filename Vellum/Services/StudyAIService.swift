import Foundation
import NaturalLanguage

struct QuizQuestion: Identifiable, Hashable {
    var id: UUID = UUID()
    var prompt: String
    var choices: [String]
    var correctIndex: Int
    var explanation: String
}

/// Offline-first Study AI service powered by Apple's NaturalLanguage framework,
/// with optional support for a user-supplied OpenAI-compatible API endpoint.
final class StudyAIService {
    static let shared = StudyAIService()
    private init() {}

    func summarize(text: String, settings: AppSettings? = nil) async -> String {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else {
            return "Add typed notes, transcribed audio, or run handwriting OCR on a page first to generate a summary."
        }

        if let settings {
            let remoteConfig = await MainActor.run { () -> (endpoint: String, apiKey: String, model: String)? in
                guard !settings.useLocalAIOnly, !settings.aiEndpointURL.isEmpty, !settings.aiAPIKey.isEmpty else {
                    return nil
                }
                return (settings.aiEndpointURL, settings.aiAPIKey, settings.aiModelName)
            }
            if let cfg = remoteConfig,
               let remote = await callRemoteAI(
                   prompt: "Summarize these study notes concisely into Key Takeaways, Definitions, and Review Questions:\n\n\(cleaned)",
                   endpointURL: cfg.endpoint,
                   apiKey: cfg.apiKey,
                   modelName: cfg.model
               ) {
                return remote
            }
        }

        return localSummarize(cleaned)
    }

    func generateFlashcards(from text: String, deckID: UUID, notebookID: UUID? = nil, pageID: UUID? = nil) -> [Flashcard] {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return [] }

        var cards: [Flashcard] = []
        let lines = cleaned.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.count > 6 }

        // 1. Parse explicit "Term: Definition" or "Q: ... / A: ..." patterns
        for line in lines {
            if let sep = line.range(of: ":") {
                let lhs = String(line[..<sep.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                let rhs = String(line[sep.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
                if lhs.count >= 2 && lhs.count <= 60 && rhs.count >= 5 {
                    cards.append(Flashcard(
                        deckID: deckID,
                        front: "What is \(lhs)?",
                        back: rhs,
                        sourceNotebookID: notebookID,
                        sourcePageID: pageID
                    ))
                }
            } else if let dash = line.range(of: " — ") ?? line.range(of: " - ") {
                let lhs = String(line[..<dash.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                let rhs = String(line[dash.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
                if lhs.count >= 2 && lhs.count <= 50 && rhs.count >= 6 {
                    cards.append(Flashcard(
                        deckID: deckID,
                        front: lhs,
                        back: rhs,
                        sourceNotebookID: notebookID,
                        sourcePageID: pageID
                    ))
                }
            }
        }

        // 2. If few cards found, generate cloze-deletion active recall cards from ranked sentences
        if cards.count < 3 {
            let sentences = splitSentences(cleaned)
            let keywords = extractKeywords(from: cleaned, limit: 8)
            for sentence in sentences where sentence.count > 22 && cards.count < 8 {
                if let kw = keywords.first(where: { sentence.localizedCaseInsensitiveContains($0) }) {
                    let blanked = sentence.replacingOccurrences(of: kw, with: "________", options: .caseInsensitive)
                    cards.append(Flashcard(
                        deckID: deckID,
                        front: "Fill in the blank:\n\(blanked)",
                        back: kw,
                        sourceNotebookID: notebookID,
                        sourcePageID: pageID
                    ))
                }
            }
        }

        return Array(cards.prefix(15))
    }

    func generateQuiz(from text: String) -> [QuizQuestion] {
        let keywords = extractKeywords(from: text, limit: 12)
        let sentences = splitSentences(text).filter { $0.count > 25 }
        guard keywords.count >= 3, !sentences.isEmpty else { return [] }

        var questions: [QuizQuestion] = []
        for sentence in sentences {
            guard questions.count < 6 else { break }
            guard let answer = keywords.first(where: { sentence.localizedCaseInsensitiveContains($0) }) else { continue }
            var distractors = keywords.filter { $0.lowercased() != answer.lowercased() }.shuffled().prefix(3).map { $0 }
            while distractors.count < 3 {
                distractors.append("None of the above")
            }
            var options = Array(distractors)
            let insertAt = Int.random(in: 0...options.count)
            options.insert(answer, at: insertAt)
            let prompt = sentence.replacingOccurrences(of: answer, with: "_____", options: .caseInsensitive)
            questions.append(QuizQuestion(
                prompt: "Complete the statement:\n\(prompt)",
                choices: options,
                correctIndex: insertAt,
                explanation: sentence
            ))
        }
        return questions
    }

    func cleanupNotes(_ text: String) -> String {
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !lines.isEmpty else { return "" }

        var formatted: [String] = []
        for (idx, line) in lines.enumerated() {
            var clean = line.replacingOccurrences(of: "  ", with: " ")
            if let first = clean.first {
                clean = first.uppercased() + clean.dropFirst()
            }
            if idx == 0 && clean.count < 60 && !clean.hasSuffix(".") {
                formatted.append("# \(clean)")
            } else if clean.hasPrefix("-") || clean.hasPrefix("*") || clean.hasPrefix("•") {
                let body = clean.dropFirst().trimmingCharacters(in: .whitespaces)
                formatted.append("• \(body)")
            } else {
                formatted.append("• \(clean)")
            }
        }
        return formatted.joined(separator: "\n")
    }

    func extractActionItems(from text: String) -> [String] {
        let triggers = ["todo", "to-do", "remember", "review", "submit", "deadline", "exam", "homework", "due", "read", "practice", "check", "email", "prepare", "finish"]
        return text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { line in
                let lower = line.lowercased()
                return lower.count > 5 && triggers.contains(where: { lower.contains($0) })
            }
    }

    // MARK: - Local NLP Helpers

    private func localSummarize(_ text: String) -> String {
        let keywords = extractKeywords(from: text, limit: 6)
        let sentences = splitSentences(text)
        let scored = sentences.map { sentence -> (String, Int) in
            let score = keywords.reduce(0) { acc, kw in
                acc + (sentence.localizedCaseInsensitiveContains(kw) ? 2 : 0)
            } + (sentence.count > 40 && sentence.count < 180 ? 1 : 0)
            return (sentence, score)
        }
        let top = scored.sorted { $0.1 > $1.1 }.prefix(4).map(\.0)
        var sections: [String] = []
        if !keywords.isEmpty {
            sections.append("KEY CONCEPTS\n" + keywords.map { "• \($0)" }.joined(separator: "\n"))
        }
        if !top.isEmpty {
            sections.append("SUMMARY HIGHLIGHTS\n" + top.map { "• \($0)" }.joined(separator: "\n"))
        }
        let actions = extractActionItems(from: text)
        if !actions.isEmpty {
            sections.append("ACTION ITEMS\n" + actions.prefix(4).map { "☐ \($0)" }.joined(separator: "\n"))
        }
        return sections.isEmpty ? text : sections.joined(separator: "\n\n")
    }

    private func splitSentences(_ text: String) -> [String] {
        let tokenizer = NLTokenizer(unit: .sentence)
        tokenizer.string = text
        var result: [String] = []
        tokenizer.enumerateTokens(in: text.startIndex..<text.endIndex) { range, _ in
            let s = String(text[range]).trimmingCharacters(in: .whitespacesAndNewlines)
            if s.count > 8 { result.append(s) }
            return true
        }
        return result
    }

    func extractKeywords(from text: String, limit: Int = 8) -> [String] {
        let stopWords: Set<String> = [
            "the", "and", "for", "that", "this", "with", "from", "are", "was", "were",
            "have", "has", "had", "not", "but", "what", "all", "can", "when", "your",
            "which", "their", "there", "will", "would", "could", "should", "into", "about",
            "also", "more", "some", "such", "than", "then", "them", "these", "those", "very",
            "just", "over", "each", "only", "used", "using", "because", "between", "through"
        ]
        let tagger = NLTagger(tagSchemes: [.lexicalClass])
        tagger.string = text
        var counts: [String: Int] = [:]
        tagger.enumerateTags(in: text.startIndex..<text.endIndex, unit: .word, scheme: .lexicalClass, options: [.omitPunctuation, .omitWhitespace]) { tag, range in
            guard tag == .noun || tag == .otherWord || tag == .verb else { return true }
            let word = String(text[range]).trimmingCharacters(in: .whitespacesAndNewlines)
            let lower = word.lowercased()
            if word.count >= 4 && !stopWords.contains(lower) {
                counts[lower, default: 0] += 1
            }
            return true
        }
        return counts.sorted { $0.value > $1.value }.prefix(limit).map { $0.key.capitalized }
    }

    private func callRemoteAI(prompt: String, endpointURL: String, apiKey: String, modelName: String) async -> String? {
        guard let url = URL(string: endpointURL) else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

        let body: [String: Any] = [
            "model": modelName,
            "messages": [
                ["role": "system", "content": "You are Vellum, a concise, brilliant study assistant."],
                ["role": "user", "content": prompt]
            ],
            "temperature": 0.4
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let choices = json["choices"] as? [[String: Any]],
                  let message = choices.first?["message"] as? [String: Any],
                  let content = message["content"] as? String else {
                return nil
            }
            return content
        } catch {
            return nil
        }
    }
}
