import Foundation

@MainActor
public final class AppStore: ObservableObject {
    @Published public var courses: [Course]
    @Published public var cards: [Card] {
        didSet { persistUserData() }
    }
    @Published public var reviewLogs: [ReviewLog] {
        didSet { persistUserData() }
    }
    @Published public var attempts: [Attempt] {
        didSet { persistUserData() }
    }
    @Published public var progressByLessonID: [String: LessonProgress] {
        didSet { persistUserData() }
    }
    @Published public var geminiAPIKey: String
    @Published public var geminiAPIKeysText: String
    @Published public var settingsMessage: String?

    private let mockGradingClient: AIGradingClient?
    private let mockChatClient: ChatLookupClient?
    private let apiKeyStore: APIKeyStore
    private let userDataStore: UserDataStore
    private var isInitializing = true

    public let srsService: SRSService
    public let cardFactory: CardFactory
    public let progressService: LessonProgressService
    public let ocrGradingService: OCRGradingService

    public init(
        courses: [Course] = [],
        cards: [Card] = [],
        reviewLogs: [ReviewLog] = [],
        attempts: [Attempt] = [],
        progressByLessonID: [String: LessonProgress] = [:],
        geminiAPIKey: String = "",
        geminiAPIKeys: [String]? = nil,
        gradingClient: AIGradingClient? = nil,
        chatClient: ChatLookupClient? = nil,
        apiKeyStore: APIKeyStore = KeychainAPIKeyStore(),
        userDataStore: UserDataStore = JSONUserDataStore(),
        srsService: SRSService = SRSService(),
        cardFactory: CardFactory = CardFactory(),
        progressService: LessonProgressService = LessonProgressService(),
        ocrGradingService: OCRGradingService = OCRGradingService()
    ) {
        self.courses = courses
        self.cards = cards
        self.reviewLogs = reviewLogs
        self.attempts = attempts
        self.progressByLessonID = progressByLessonID
        self.geminiAPIKey = geminiAPIKey
        self.geminiAPIKeysText = (geminiAPIKeys ?? [geminiAPIKey])
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
        self.mockGradingClient = gradingClient
        self.mockChatClient = chatClient
        self.apiKeyStore = apiKeyStore
        self.userDataStore = userDataStore
        self.srsService = srsService
        self.cardFactory = cardFactory
        self.progressService = progressService
        self.ocrGradingService = ocrGradingService
        self.isInitializing = false
    }

    public var dueCards: [Card] {
        srsService.dueCards(from: cards)
    }

    public var hasGeminiAPIKey: Bool {
        !geminiAPIKeys.isEmpty
    }

    public var geminiAPIKeys: [String] {
        var seen: Set<String> = []
        return geminiAPIKeysText
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .filter { seen.insert($0).inserted }
    }

    public static func live(bundle: Bundle = .main) -> AppStore {
        let apiKeyStore = KeychainAPIKeyStore()
        let userDataStore = JSONUserDataStore()
        let loadedUserData = (try? userDataStore.load()) ?? PersistedUserData()
        let courses = Self.loadBundledCourses(bundle: bundle)

        return AppStore(
            courses: courses,
            cards: loadedUserData.cards,
            reviewLogs: loadedUserData.reviewLogs,
            attempts: loadedUserData.attempts,
            progressByLessonID: loadedUserData.progressByLessonID,
            geminiAPIKey: apiKeyStore.loadGeminiAPIKey(),
            geminiAPIKeys: apiKeyStore.loadGeminiAPIKeys(),
            apiKeyStore: apiKeyStore,
            userDataStore: userDataStore
        )
    }

    public func saveGeminiAPIKey() {
        do {
            try apiKeyStore.saveGeminiAPIKeys(geminiAPIKeys)
            geminiAPIKey = geminiAPIKeys.first ?? ""
            settingsMessage = "\(geminiAPIKeys.count)件のキーを保存しました"
        } catch {
            settingsMessage = "保存に失敗しました: \(error.localizedDescription)"
        }
    }

    public func submitAttempt(
        lesson: Lesson,
        exercise: Exercise,
        inputMode: AnswerInputMode,
        gradingMode: GradingMode,
        answerText: String,
        drawingData: Data?
    ) async throws -> GradingResult {
        let gradingExercise = lesson.exercisePreparedForGrading(exercise)
        let result: GradingResult
        switch gradingMode {
        case .ai:
            result = try await gradeWithAvailableAIKeys(
                exercise: gradingExercise,
                answerText: answerText,
                drawingData: drawingData
            )
        case .ocr:
            result = try await ocrGradingService.grade(exercise: gradingExercise, answerText: answerText, drawingData: drawingData)
        }
        let attempt = Attempt(
            lessonID: lesson.id,
            exerciseID: exercise.id,
            inputMode: inputMode,
            submittedAnswer: answerText,
            gradingResult: result
        )
        attempts.append(attempt)
        progressByLessonID[lesson.id] = progressService.recordAttempt(
            attempt,
            lesson: lesson,
            progress: progressByLessonID[lesson.id]
        )
        return result
    }

    private func gradeWithAvailableAIKeys(
        exercise: Exercise,
        answerText: String,
        drawingData: Data?
    ) async throws -> GradingResult {
        if let mockGradingClient {
            return try await mockGradingClient.grade(exercise: exercise, answerText: answerText, drawingData: drawingData)
        }

        let keys = geminiAPIKeys
        guard !keys.isEmpty else {
            throw GeminiClientError.missingAPIKey
        }

        var lastError: Error?
        for key in keys {
            do {
                return try await GeminiAIClient(apiKey: key).grade(
                    exercise: exercise,
                    answerText: answerText,
                    drawingData: drawingData
                )
            } catch {
                lastError = error
            }
        }

        throw lastError ?? GeminiClientError.missingAPIKey
    }

    public func lookupChat(
        _ text: String,
        preferredLanguage: Language?,
        explanationLanguage: ChatExplanationLanguage = .japanese
    ) async throws -> ChatLookupResult {
        if let mockChatClient {
            return try await mockChatClient.lookup(
                text,
                preferredLanguage: preferredLanguage,
                explanationLanguage: explanationLanguage
            )
        }

        let keys = geminiAPIKeys
        guard !keys.isEmpty else {
            throw GeminiClientError.missingAPIKey
        }

        var lastError: Error?
        for key in keys {
            do {
                return try await GeminiAIClient(apiKey: key).lookup(
                    text,
                    preferredLanguage: preferredLanguage,
                    explanationLanguage: explanationLanguage
                )
            } catch {
                lastError = error
            }
        }

        throw lastError ?? GeminiClientError.missingAPIKey
    }

    @discardableResult
    public func createCards(from drafts: [CardDraft], source: CardSource) -> [Card] {
        let newCards = cardFactory.makeCards(from: drafts, source: source)
        cards.append(contentsOf: newCards)
        return newCards
    }

    public func deleteCards(withIDs ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        cards.removeAll { ids.contains($0.id) }
        reviewLogs.removeAll { ids.contains($0.cardID) }
    }

    public func deleteCard(_ card: Card) {
        deleteCards(withIDs: [card.id])
    }

    public func review(card: Card, rating: ReviewRating) {
        guard let index = cards.firstIndex(where: { $0.id == card.id }) else { return }
        let outcome = srsService.review(card: cards[index], rating: rating)
        cards[index] = outcome.card
        reviewLogs.append(outcome.log)
    }

    private func persistUserData() {
        guard !isInitializing else { return }
        do {
            try userDataStore.save(
                PersistedUserData(
                    cards: cards,
                    reviewLogs: reviewLogs,
                    attempts: attempts,
                    progressByLessonID: progressByLessonID
                )
            )
        } catch {
            settingsMessage = "学習データの保存に失敗しました: \(error.localizedDescription)"
        }
    }

    private static func loadBundledCourses(bundle: Bundle) -> [Course] {
        let loader = ContentLoader()
        if let contentURL = bundle.url(forResource: "content", withExtension: nil),
           let courses = try? loader.loadContent(rootURL: contentURL),
           courses.contains(where: { !$0.units.isEmpty }) {
            return courses
        }

        let sourceRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let fallbackURL = sourceRoot.appendingPathComponent("content")
        if let courses = try? loader.loadContent(rootURL: fallbackURL),
           courses.contains(where: { !$0.units.isEmpty }) {
            return courses
        }

        return preview.courses
    }
}

extension AppStore {
    public static var preview: AppStore {
        let lesson = Lesson(
            id: "german-a0-lesson-1",
            language: .german,
            level: .a0,
            unitID: "german-a0-unit-1",
            titleJa: "あいさつ",
            goalJa: "基本のあいさつを1文で書ける",
            lessonSections: [
                LessonSection(
                    id: "intro",
                    titleJa: "Halloを使う",
                    bodyJa: "ドイツ語では、短いあいさつから会話を始めます。",
                    examples: [
                        ExampleSentence(id: "ex1", text: "Hallo!", translationJa: "こんにちは。")
                    ]
                )
            ],
            targetGrammar: ["短い平叙文"],
            targetVocab: [
                VocabularyItem(
                    id: "de-hallo",
                    language: .german,
                    term: "Hallo",
                    reading: nil,
                    meaningJa: "こんにちは",
                    example: "Hallo, Anna.",
                    exampleTranslationJa: "こんにちは、アンナ。",
                    level: .a0
                )
            ],
            exercises: [
                Exercise(
                    id: "german-a0-ex-1",
                    type: .handwritingAnswer,
                    language: .german,
                    level: .a0,
                    promptJa: "「こんにちは、アンナ。」をドイツ語で書いてください。",
                    expectedAnswers: ["Hallo, Anna."],
                    acceptableAnswers: ["Hallo Anna."],
                    grading: GradingSpec(checks: ["語順", "あいさつ表現"], allowMinorTypos: true),
                    targetVocab: ["Hallo"],
                    targetGrammar: ["短い平叙文"]
                )
            ]
        )
        let mock = MockAIClient(
            gradingResult: GradingResult(
                recognizedText: "Hallo, Anna.",
                isCorrect: true,
                score: 1,
                correctedAnswer: "Hallo, Anna.",
                feedbackJa: "よくできました。語順も自然です。",
                mistakes: [],
                cardsToCreate: [
                    CardDraft(front: "Hallo", back: "こんにちは", language: .german)
                ]
            ),
            chatResult: ChatLookupResult(
                input: "Hej",
                meaningJa: "スウェーデン語の気軽なあいさつ",
                translationJa: "こんにちは",
                example: "Hej, jag heter Sara.",
                exampleTranslationJa: "こんにちは、私はサラです。",
                nuanceJa: "日常的で幅広く使えます。",
                detectedLanguage: .swedish,
                cardCandidates: [
                    CardDraft(front: "Hej", back: "こんにちは", language: .swedish)
                ]
            )
        )
        return AppStore(
            courses: [
                Course(
                    id: "german-course",
                    language: .german,
                    titleJa: "ドイツ語コース",
                    levels: [.a0, .a1, .a2],
                    units: [
                        Unit(id: "german-a0-unit-1", language: .german, level: .a0, titleJa: "最初の表現", lessons: [lesson])
                    ]
                )
            ],
            gradingClient: mock,
            chatClient: mock
        )
    }
}
