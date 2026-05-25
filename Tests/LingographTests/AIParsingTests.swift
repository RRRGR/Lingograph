import XCTest
@testable import Lingograph

final class AIParsingTests: XCTestCase {
    func testParsesGradingResponse() throws {
        let json = """
        {
          "recognized_text": "Hallo Anna",
          "is_correct": false,
          "score": 0.7,
          "corrected_answer": "Hallo, Anna.",
          "feedback_ja": "カンマとピリオドを直すと自然です。",
          "mistakes": [
            {
              "original": "Hallo Anna",
              "correction": "Hallo, Anna.",
              "explanation_ja": "呼びかけの区切りを入れます。"
            }
          ],
          "cards_to_create": [
            {
              "front": "Hallo",
              "back": "こんにちは",
              "language": "german"
            }
          ]
        }
        """.data(using: .utf8)!

        let result = try JSONDecoder.lingographContentDecoder.decode(GradingResult.self, from: json)

        XCTAssertEqual(result.recognizedText, "Hallo Anna")
        XCTAssertFalse(result.isCorrect)
        XCTAssertEqual(result.score, 0.7)
        XCTAssertEqual(result.mistakes.first?.correction, "Hallo, Anna.")
        XCTAssertEqual(result.cardsToCreate.first?.language, .german)
    }

    func testMockAIGradingDoesNotCallNetwork() async throws {
        let expected = GradingResult(
            recognizedText: "Hej, Sara.",
            isCorrect: true,
            score: 1,
            correctedAnswer: "Hej, Sara.",
            feedbackJa: "自然です。",
            mistakes: [],
            cardsToCreate: [CardDraft(front: "Hej", back: "こんにちは", language: .swedish)]
        )
        let mock = MockAIClient(
            gradingResult: expected,
            chatResult: ChatLookupResult(
                input: "Hej",
                meaningJa: "あいさつ",
                translationJa: "こんにちは",
                example: "Hej!",
                exampleTranslationJa: "こんにちは。",
                nuanceJa: "気軽です。",
                detectedLanguage: .swedish,
                cardCandidates: []
            )
        )

        let result = try await mock.grade(exercise: sampleExercise(), answerText: "Hej, Sara.", drawingData: nil)
        XCTAssertEqual(result, expected)
    }

    func testParsesChatResponseWithEnglishExplanationLanguage() throws {
        let json = """
        {
          "input": "lagom",
          "explanation_language": "english",
          "meaning": "A Swedish word meaning just the right amount.",
          "translation": "just enough / moderate",
          "example": "Det är lagom varmt.",
          "example_translation": "It is pleasantly warm.",
          "nuance": "It often implies balance and moderation.",
          "detected_language": "swedish",
          "card_candidates": [
            {
              "front": "lagom",
              "back": "just the right amount",
              "language": "swedish"
            }
          ]
        }
        """.data(using: .utf8)!

        let result = try JSONDecoder.lingographContentDecoder.decode(ChatLookupResult.self, from: json)

        XCTAssertEqual(result.explanationLanguage, .english)
        XCTAssertEqual(result.meaning, "A Swedish word meaning just the right amount.")
        XCTAssertEqual(result.exampleTranslation, "It is pleasantly warm.")
        XCTAssertEqual(result.cardCandidates.first?.back, "just the right amount")
    }

    func testParsesLegacyJapaneseChatResponse() throws {
        let json = """
        {
          "input": "Hej",
          "meaning_ja": "あいさつ",
          "translation_ja": "こんにちは",
          "example": "Hej!",
          "example_translation_ja": "こんにちは。",
          "nuance_ja": "気軽です。",
          "detected_language": "swedish",
          "card_candidates": []
        }
        """.data(using: .utf8)!

        let result = try JSONDecoder.lingographContentDecoder.decode(ChatLookupResult.self, from: json)

        XCTAssertEqual(result.explanationLanguage, .japanese)
        XCTAssertEqual(result.meaning, "あいさつ")
        XCTAssertEqual(result.translation, "こんにちは")
        XCTAssertEqual(result.nuance, "気軽です。")
    }

    func testOCRLocalGradingMatchesAcceptableAnswer() async throws {
        let exercise = Exercise(
            id: "ex",
            type: .handwritingAnswer,
            language: .cantonese,
            level: .a0,
            promptJa: "「こんにちは。」を広東語で書いてください。",
            expectedAnswers: ["你好。"],
            acceptableAnswers: ["你好", "nei5 hou2"],
            grading: GradingSpec(checks: ["文字", "Jyutping"], allowMinorTypos: true),
            targetVocab: ["你好"],
            targetGrammar: ["短いあいさつ文"]
        )

        let result = try await OCRGradingService().grade(
            exercise: exercise,
            answerText: "nei5 hou2",
            drawingData: nil
        )

        XCTAssertTrue(result.isCorrect)
        XCTAssertEqual(result.score, 1)
        XCTAssertEqual(result.recognizedText, "nei5 hou2")
    }
}
