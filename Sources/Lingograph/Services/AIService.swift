import Foundation
#if os(iOS) && canImport(PencilKit) && canImport(UIKit)
import PencilKit
import UIKit
#endif

public protocol AIGradingClient: Sendable {
    func grade(exercise: Exercise, answerText: String, drawingData: Data?) async throws -> GradingResult
}

public protocol ChatLookupClient: Sendable {
    func lookup(_ text: String, preferredLanguage: Language?, explanationLanguage: ChatExplanationLanguage) async throws -> ChatLookupResult
}

public enum GeminiClientError: Error, Equatable {
    case missingAPIKey
    case invalidURL
    case invalidResponse(String)
    case decodingFailed(String)
}

extension GeminiClientError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            "Gemini APIキーが未設定です。Settingsで保存してください。"
        case .invalidURL:
            "Gemini APIのURLを作成できませんでした。"
        case .invalidResponse(let message):
            "Gemini APIの応答が不正です: \(message)"
        case .decodingFailed(let message):
            "GeminiのJSON解析に失敗しました: \(message)"
        }
    }
}

public struct GeminiAIClient: AIGradingClient, ChatLookupClient {
    private let apiKey: String?
    private let urlSession: URLSessionProtocol
    private let decoder: JSONDecoder

    public init(
        apiKey: String? = ProcessInfo.processInfo.environment["GEMINI_API_KEY"],
        urlSession: URLSessionProtocol = URLSession.shared,
        decoder: JSONDecoder = JSONDecoder.lingographContentDecoder
    ) {
        self.apiKey = apiKey
        self.urlSession = urlSession
        self.decoder = decoder
    }

    public func grade(exercise: Exercise, answerText: String, drawingData: Data?) async throws -> GradingResult {
        let imageData = Self.pngData(fromPencilDrawingData: drawingData)
        let prompt = """
        You are grading a beginner language-learning written answer.
        Return valid JSON only. Do not use markdown.

        Required JSON shape:
        {
          "recognized_text": "string",
          "is_correct": true,
          "score": 0.0,
          "corrected_answer": "string",
          "feedback_ja": "日本語の短いフィードバック",
          "mistakes": [{"original":"string","correction":"string","explanation_ja":"日本語"}],
          "cards_to_create": [{"front":"string","back":"string","language":"\(exercise.language.rawValue)"}]
        }

        If an image is attached, first read the handwritten answer from the image.
        For Cantonese grading:
        - Chinese-character-only answers can receive full credit when they match the expected answer.
        - If the learner wrote Jyutping, grade the Jyutping against acceptable answers that look like romanization with tone numbers.
        - If the learner wrote both Chinese characters and Jyutping, evaluate both and explain any Jyutping tone/spelling mistakes in Japanese.
        - Do not mark a correct Chinese-character answer wrong only because Jyutping is absent.

        Prompt in Japanese: \(exercise.promptJa)
        Language: \(exercise.language.rawValue)
        Expected answers: \(exercise.expectedAnswers.joined(separator: " / "))
        Acceptable answers: \(exercise.acceptableAnswers.joined(separator: " / "))
        Grading checks: \(exercise.grading.checks.joined(separator: " / "))
        Typed or manually recognized answer text: \(answerText.isEmpty ? "(empty)" : answerText)
        """
        let data = try await requestGemini(prompt: prompt, imageData: imageData, responseSchema: Self.gradingResponseSchema(language: exercise.language))
        do {
            return try decoder.decode(GradingResult.self, from: data)
        } catch {
            throw GeminiClientError.decodingFailed(error.localizedDescription)
        }
    }

    public func lookup(
        _ text: String,
        preferredLanguage: Language?,
        explanationLanguage: ChatExplanationLanguage = .japanese
    ) async throws -> ChatLookupResult {
        let prompt = """
        Explain this word or sentence for a language learner.
        Return only JSON with keys:
        input, explanation_language, meaning, translation, example, example_translation, nuance, detected_language, card_candidates.
        Preferred language: \(preferredLanguage?.rawValue ?? "auto")
        Explanation language: \(explanationLanguage.promptDescription(preferredLanguage: preferredLanguage))
        Write meaning, translation, example_translation, nuance, and card candidate backs in the explanation language.
        Set explanation_language exactly to "\(explanationLanguage.rawValue)".
        Input: \(text)
        """
        let data = try await requestGemini(prompt: prompt, imageData: nil, responseSchema: Self.chatResponseSchema)
        do {
            return try decoder.decode(ChatLookupResult.self, from: data)
        } catch {
            throw GeminiClientError.decodingFailed(error.localizedDescription)
        }
    }

    private func requestGemini(prompt: String, imageData: Data?, responseSchema: [String: Any]) async throws -> Data {
        guard let apiKey, !apiKey.isEmpty else { throw GeminiClientError.missingAPIKey }
        guard let escapedKey = apiKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(escapedKey)") else {
            throw GeminiClientError.invalidURL
        }

        var parts: [[String: Any]] = [["text": prompt]]
        if let imageData {
            parts.append([
                "inline_data": [
                    "mime_type": "image/png",
                    "data": imageData.base64EncodedString()
                ]
            ])
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "contents": [
                ["parts": parts]
            ],
            "generationConfig": [
                "temperature": 0.1,
                "responseMimeType": "application/json",
                "responseSchema": responseSchema
            ]
        ])

        let (data, response) = try await urlSession.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? "HTTP response was not UTF-8"
            throw GeminiClientError.invalidResponse(body)
        }

        let envelope: GeminiEnvelope
        do {
            envelope = try decoder.decode(GeminiEnvelope.self, from: data)
        } catch {
            let body = String(data: data, encoding: .utf8) ?? error.localizedDescription
            throw GeminiClientError.invalidResponse(body)
        }
        guard let text = envelope.candidates.first?.content.parts.first?.text,
              let jsonData = Self.extractJSONData(from: text) else {
            throw GeminiClientError.invalidResponse("JSON text was empty")
        }
        return jsonData
    }

    private static func extractJSONData(from text: String) -> Data? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let data = trimmed.data(using: .utf8) {
            return data
        }
        return nil
    }

    private static func pngData(fromPencilDrawingData data: Data?) -> Data? {
        #if os(iOS) && canImport(PencilKit) && canImport(UIKit)
        guard let data,
              let drawing = try? PKDrawing(data: data),
              !drawing.strokes.isEmpty else {
            return nil
        }
        var bounds = drawing.bounds
        if bounds.isNull || bounds.isEmpty {
            bounds = CGRect(x: 0, y: 0, width: 1200, height: 600)
        } else {
            bounds = bounds.insetBy(dx: -40, dy: -40)
        }
        let image = drawing.image(from: bounds, scale: 2)
        return image.pngData()
        #else
        return nil
        #endif
    }

    private static func gradingResponseSchema(language: Language) -> [String: Any] {
        [
            "type": "object",
            "properties": [
                "recognized_text": ["type": "string"],
                "is_correct": ["type": "boolean"],
                "score": ["type": "number"],
                "corrected_answer": ["type": "string"],
                "feedback_ja": ["type": "string"],
                "mistakes": [
                    "type": "array",
                    "items": [
                        "type": "object",
                        "properties": [
                            "original": ["type": "string"],
                            "correction": ["type": "string"],
                            "explanation_ja": ["type": "string"]
                        ],
                        "required": ["original", "correction", "explanation_ja"]
                    ]
                ],
                "cards_to_create": [
                    "type": "array",
                    "items": [
                        "type": "object",
                        "properties": [
                            "front": ["type": "string"],
                            "back": ["type": "string"],
                            "language": ["type": "string", "enum": [language.rawValue]]
                        ],
                        "required": ["front", "back", "language"]
                    ]
                ]
            ],
            "required": ["recognized_text", "is_correct", "score", "corrected_answer", "feedback_ja", "mistakes", "cards_to_create"]
        ]
    }

    private static var chatResponseSchema: [String: Any] {
        [
            "type": "object",
            "properties": [
                "input": ["type": "string"],
                "explanation_language": ["type": "string", "enum": ChatExplanationLanguage.allCases.map(\.rawValue)],
                "meaning": ["type": "string"],
                "translation": ["type": "string"],
                "example": ["type": "string"],
                "example_translation": ["type": "string"],
                "nuance": ["type": "string"],
                "detected_language": ["type": "string", "enum": Language.allCases.map(\.rawValue)],
                "card_candidates": [
                    "type": "array",
                    "items": [
                        "type": "object",
                        "properties": [
                            "front": ["type": "string"],
                            "back": ["type": "string"],
                            "language": ["type": "string", "enum": Language.allCases.map(\.rawValue)]
                        ],
                        "required": ["front", "back", "language"]
                    ]
                ]
            ],
            "required": ["input", "explanation_language", "meaning", "translation", "example", "example_translation", "nuance", "detected_language", "card_candidates"]
        ]
    }
}

public protocol URLSessionProtocol: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

extension URLSession: URLSessionProtocol {}

private struct GeminiEnvelope: Codable {
    var candidates: [Candidate]

    struct Candidate: Codable {
        var content: Content
    }

    struct Content: Codable {
        var parts: [Part]
    }

    struct Part: Codable {
        var text: String
    }
}

public struct MockAIClient: AIGradingClient, ChatLookupClient {
    public var gradingResult: GradingResult
    public var chatResult: ChatLookupResult

    public init(gradingResult: GradingResult, chatResult: ChatLookupResult) {
        self.gradingResult = gradingResult
        self.chatResult = chatResult
    }

    public func grade(exercise: Exercise, answerText: String, drawingData: Data?) async throws -> GradingResult {
        gradingResult
    }

    public func lookup(
        _ text: String,
        preferredLanguage: Language?,
        explanationLanguage: ChatExplanationLanguage = .japanese
    ) async throws -> ChatLookupResult {
        chatResult
    }
}
