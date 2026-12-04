import Foundation

#if os(iOS) && canImport(PencilKit) && canImport(UIKit) && canImport(Vision)
import PencilKit
import UIKit
import Vision
#endif

public enum OCRGradingError: Error, Equatable {
    case handwritingOCRUnavailable
}

extension OCRGradingError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .handwritingOCRUnavailable:
            "この環境では手書きOCRを利用できません。キーボード入力かAI採点を使ってください。"
        }
    }
}

public struct OCRGradingService: Sendable {
    public init() {}

    public func grade(exercise: Exercise, answerText: String, drawingData: Data?) async throws -> GradingResult {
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
        let normalizedRecognition = recognizedText.normalizedForLocalGrading
        let correctAnswer = exercise.expectedAnswers.first ?? ""
        let isCorrect = candidates.contains { $0.normalizedForLocalGrading == normalizedRecognition }

        let feedback: String
        let mistakes: [Mistake]
        if isCorrect {
            feedback = "OCRで読み取った回答が正答候補と一致しました。"
            mistakes = []
        } else {
            feedback = "OCRで読み取った回答は正答候補と一致しませんでした。文字の形やJyutpingの声調番号を確認してください。"
            mistakes = [
                Mistake(
                    original: recognizedText.isEmpty ? "(未認識)" : recognizedText,
                    correction: correctAnswer,
                    explanationJa: "OCR採点では、読み取った文字列を正答候補と比較しています。"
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

private extension String {
    var normalizedForLocalGrading: String {
        lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "。", with: "")
            .replacingOccurrences(of: "，", with: "")
            .replacingOccurrences(of: "、", with: "")
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: "?", with: "")
            .replacingOccurrences(of: "？", with: "")
            .replacingOccurrences(of: "!", with: "")
            .replacingOccurrences(of: "！", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "\n", with: "")
            .replacingOccurrences(of: "\t", with: "")
    }
}
