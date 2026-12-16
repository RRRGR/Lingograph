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

    func testChatPromptSeparatesInputTargetAndExplanationLanguages() {
        let prompt = GeminiAIClient.chatPrompt(
            text: "今日は時間ありますか？",
            inputLanguage: .japanese,
            targetLanguage: .english,
            explanationLanguage: .japanese
        )

        XCTAssertTrue(prompt.contains("Input language: japanese"))
        XCTAssertTrue(prompt.contains("Target translation language: english"))
        XCTAssertTrue(prompt.contains("Explanation language: Japanese"))
        XCTAssertTrue(prompt.contains("put the original input expression on the front"))
        XCTAssertTrue(prompt.contains("translated target-language expression on the back"))
        XCTAssertTrue(prompt.contains("Input: 今日は時間ありますか？"))
    }

    func testCantoneseTargetPromptRequiresJyutpingInExplanationAndCards() {
        let prompt = GeminiAIClient.chatPrompt(
            text: "今日は時間ありますか？",
            inputLanguage: .japanese,
            targetLanguage: .cantonese,
            explanationLanguage: .japanese
        )

        XCTAssertTrue(prompt.contains("Target translation language: cantonese"))
        XCTAssertTrue(prompt.contains("use Traditional Chinese"))
        XCTAssertTrue(prompt.contains("Jyutping with tone numbers"))
        XCTAssertTrue(prompt.contains("every card candidate back"))
        XCTAssertTrue(prompt.contains("Format card backs as the Cantonese expression followed by its Jyutping"))
        XCTAssertTrue(prompt.contains("Do not put the Cantonese answer on the card front"))
        XCTAssertTrue(prompt.contains("never Mandarin Pinyin"))
    }

    func testChatModelsAreTriedInRequestedFallbackOrder() async throws {
        let session = ChatFallbackURLSession()
        let client = GeminiAIClient(apiKey: "test-key", urlSession: session)

        let result = try await client.lookup(
            "Hej",
            preferredLanguage: .swedish,
            targetLanguage: nil,
            explanationLanguage: .japanese
        )

        XCTAssertEqual(result.input, "Hej")
        let requestedModelIDs = await session.requestedModelIDs
        XCTAssertEqual(requestedModelIDs, GeminiAIClient.chatModelIDs)
    }

    func testGuidedWritingRejectsLocalGrading() async throws {
        let exercise = Exercise(
            id: "writing", type: .guidedWriting, language: .german, level: .b2,
            promptJa: "意見を書いてください。", expectedAnswers: ["Ich lerne heute Deutsch."],
            acceptableAnswers: [], grading: GradingSpec(checks: ["意味"], allowMinorTypos: false),
            targetVocab: [], targetGrammar: []
        )
        do {
            _ = try await OCRGradingService().grade(exercise: exercise, answerText: "Heute lerne ich Deutsch.", drawingData: nil)
            XCTFail("Free writing must not be scored by local exact matching")
        } catch let error as OCRGradingError {
            XCTAssertEqual(error, .guidedWritingRequiresAI)
        }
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

private actor ChatFallbackURLSession: URLSessionProtocol {
    private(set) var requestedModelIDs: [String] = []

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let modelID = request.url?
            .pathComponents
            .first(where: { $0.hasPrefix("gemini-") })?
            .replacingOccurrences(of: ":generateContent", with: "") ?? ""
        requestedModelIDs.append(modelID)

        let statusCode = requestedModelIDs.count == GeminiAIClient.chatModelIDs.count ? 200 : 503
        let body = statusCode == 200 ? Self.successResponse : Data("temporarily unavailable".utf8)
        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: statusCode,
            httpVersion: nil,
            headerFields: nil
        )!
        return (body, response)
    }

    private static let successResponse: Data = {
        let chatJSON = #"{"input":"Hej","explanation_language":"japanese","meaning":"あいさつ","translation":"こんにちは","example":"Hej!","example_translation":"こんにちは。","nuance":"気軽です。","detected_language":"swedish","card_candidates":[]}"#
        let envelope = [
            "candidates": [[
                "content": ["parts": [["text": chatJSON]]]
            ]]
        ]
        return try! JSONSerialization.data(withJSONObject: envelope)
    }()
}
