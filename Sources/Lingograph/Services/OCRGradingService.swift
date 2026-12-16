import Foundation

#if os(iOS) && canImport(PencilKit) && canImport(UIKit) && canImport(Vision)
import PencilKit
import UIKit
import Vision
#endif

public enum OCRGradingError: Error, Equatable {
    case handwritingOCRUnavailable
    case guidedWritingRequiresAI
}

extension OCRGradingError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .handwritingOCRUnavailable:
            "この環境では手書きOCRを利用できません。キーボード入力かAI採点を使ってください。"
        case .guidedWritingRequiresAI:
            "自由作文はローカル採点できません。AI採点を選ぶか、模範解答と自分の回答を比較してください。"
        }
    }
}

public struct OCRGradingService: Sendable {
    public init() {}

    public func grade(exercise: Exercise, answerText: String, drawingData: Data?) async throws -> GradingResult {
        guard exercise.type != .guidedWriting else { throw OCRGradingError.guidedWritingRequiresAI }
        let recognizedText: String
        if !answerText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            recognizedText = answerText
        } else {
            recognizedText = try await recognizeText(from: drawingData, exercise: exercise)
        }

        return LocalAnswerGrader.grade(exercise: exercise, recognizedText: recognizedText)
    }

    private func recognizeText(from drawingData: Data?, exercise: Exercise) async throws -> String {
        #if os(iOS) && canImport(PencilKit) && canImport(UIKit) && canImport(Vision)
        guard let image = Self.image(fromPencilDrawingData: drawingData),
              let cgImage = image.cgImage else {
            return ""
        }

        let recognitionLanguageSets = [
            Self.recognitionLanguages(for: exercise.language),
            ["zh-Hant", "en-US"],
            ["en-US"]
        ]
        let customWords = Self.customWords(for: exercise)

        var bestRecognized = ""
        var lastError: Error?
        for languages in recognitionLanguageSets {
            do {
                let recognized = try await Self.performRecognition(
                    cgImage: cgImage,
                    languages: languages,
                    customWords: customWords
                )
                if !recognized.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return recognized
                }
                bestRecognized = recognized
            } catch {
                lastError = error
            }
        }

        if let lastError, bestRecognized.isEmpty {
            throw lastError
        }
        return bestRecognized
        #else
        throw OCRGradingError.handwritingOCRUnavailable
        #endif
    }

    #if os(iOS) && canImport(UIKit) && canImport(Vision)
    private static func performRecognition(
        cgImage: CGImage,
        languages: [String],
        customWords: [String]
    ) async throws -> String {
        return try await withCheckedThrowingContinuation { continuation in
            let request = VNRecognizeTextRequest { request, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                let recognized = (request.results as? [VNRecognizedTextObservation])?
                    .compactMap { $0.topCandidates(1).first?.string }
                    .joined(separator: " ") ?? ""
                continuation.resume(returning: recognized)
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = false
            request.recognitionLanguages = languages
            request.customWords = customWords

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    private static func recognitionLanguages(for language: Language) -> [String] {
        switch language {
        case .cantonese:
            ["zh-Hant", "en-US"]
        case .german:
            ["de-DE", "en-US"]
        case .korean:
            ["ko-KR", "en-US"]
        case .swedish:
            ["sv-SE", "en-US"]
        case .finnish:
            ["fi-FI", "en-US"]
        case .english:
            ["en-US"]
        case .japanese:
            ["ja-JP", "en-US"]
        }
    }

    private static func customWords(for exercise: Exercise) -> [String] {
        Array(Set(exercise.expectedAnswers + exercise.acceptableAnswers + exercise.targetVocab))
    }
    #endif

    #if os(iOS) && canImport(PencilKit) && canImport(UIKit)
    private static func image(fromPencilDrawingData data: Data?) -> UIImage? {
        guard let data,
              let drawing = try? PKDrawing(data: data),
              !drawing.strokes.isEmpty else {
            return nil
        }
        let strokeBounds = drawing.bounds.isNull || drawing.bounds.isEmpty
            ? CGRect(x: 0, y: 0, width: 1200, height: 600)
            : drawing.bounds
        let bounds = strokeBounds.insetBy(dx: -96, dy: -96)
        let drawingImage = drawing.image(from: bounds, scale: 3)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: drawingImage.size, format: format)
        return renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: drawingImage.size))
            drawingImage.draw(in: CGRect(origin: .zero, size: drawingImage.size))
        }
    }
    #endif
}

public struct LocalAnswerGrader: Sendable {
    public static func grade(exercise: Exercise, recognizedText: String) -> GradingResult {
        let candidates = exercise.expectedAnswers + exercise.acceptableAnswers
        let normalizedRecognition = normalize(recognizedText, language: exercise.language)
        let correctAnswer = exercise.expectedAnswers.first ?? ""
        let isCorrect = !normalizedRecognition.isEmpty && candidates.contains { normalize($0, language: exercise.language) == normalizedRecognition }

        let feedback: String
        let mistakes: [Mistake]
        if isCorrect {
            feedback = "回答が正答候補と一致しました。"
            mistakes = []
        } else {
            feedback = "正答候補と一致しませんでした。綴り・語順・空白を確認してください。別の正しい表現ならAI採点を試せます。"
            mistakes = [
                Mistake(
                    original: recognizedText.isEmpty ? "(未認識)" : recognizedText,
                    correction: correctAnswer,
                    explanationJa: "ローカル採点は正答候補との比較です。別解の意味・自然さは判断しません。"
                )
            ]
        }

        return GradingResult(
            recognizedText: recognizedText,
            isCorrect: isCorrect,
            score: isCorrect ? 1 : 0,
            correctedAnswer: isCorrect ? recognizedText : correctAnswer,
            feedbackJa: feedback,
            mistakes: mistakes,
            cardsToCreate: []
        )
    }
}

private extension LocalAnswerGrader {
    static func normalize(_ text: String, language: Language) -> String {
        var value = text.precomposedStringWithCanonicalMapping
            .trimmingCharacters(in: .whitespacesAndNewlines)
        // Ignore only terminal sentence punctuation; retain internal punctuation and word boundaries.
        let terminal = CharacterSet(charactersIn: "。！？.!?")
        while let scalar = value.unicodeScalars.last, terminal.contains(scalar) {
            value.unicodeScalars.removeLast()
        }
        value = value.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        if language == .cantonese || language == .japanese {
            // Han script may be written without spaces; keep Jyutping syllable boundaries.
            if value.unicodeScalars.contains(where: { (0x3400...0x9FFF).contains($0.value) || (0x20000...0x3134F).contains($0.value) }) {
                return value.replacingOccurrences(of: " ", with: "")
            }
            return value.lowercased()
        }
        return value
    }
}
