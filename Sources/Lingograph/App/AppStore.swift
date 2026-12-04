import Foundation

private enum SyncSettingsPersistenceError: LocalizedError {
    case verificationFailed

    var errorDescription: String? {
        "保存後の同期設定を確認できませんでした。"
    }
}

@MainActor
public final class AppStore: ObservableObject {
    @Published public var courses: [Course]
    @Published public var vocabularyCatalog: VocabularyCatalog
    @Published public var vocabularyLoadError: String?
    public let vocabularyService = VocabularyService()
    @Published public var decks: [Deck] {
        didSet { persistUserData() }
    }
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
    @Published public var wordKnowledge: WordKnowledge {
        didSet { persistUserData() }
    }
    @Published public var contentLoadError: String?
    @Published public var studyOptions: StudyOptions {
        didSet {
            if !isUpdatingStudyOptionsTimestamp, studyOptions.updatedAt == oldValue.updatedAt {
                isUpdatingStudyOptionsTimestamp = true
                studyOptions.updatedAt = Date()
                isUpdatingStudyOptionsTimestamp = false
            }
            persistUserData()
        }
    }
    @Published public var syncMetadata: SyncMetadata {
        didSet { persistUserData() }
    }
    @Published public var geminiAPIKey: String
    @Published public var geminiAPIKeysText: String
    @Published public var syncServerURLText: String
    @Published public var syncAuthTokenText: String
    @Published public var settingsMessage: String?
    @Published public var syncStatusMessage: String?
    @Published public var isSyncing = false

    private let mockGradingClient: AIGradingClient?
    private let mockChatClient: ChatLookupClient?
    private let apiKeyStore: APIKeyStore
    private let userDataStore: UserDataStore
    private var isInitializing = true
    private var isUpdatingStudyOptionsTimestamp = false

    public let srsService: SRSService
    public let cardFactory: CardFactory
    public let cardLibraryService: CardLibraryService
    public let remoteSyncService: RemoteSyncService
    public let progressService: LessonProgressService
    public let ocrGradingService: OCRGradingService

    public init(
        courses: [Course] = [],
        vocabularyCatalog: VocabularyCatalog = VocabularyCatalog(),
        decks: [Deck] = [],
        cards: [Card] = [],
        reviewLogs: [ReviewLog] = [],
        attempts: [Attempt] = [],
        progressByLessonID: [String: LessonProgress] = [:],
        wordKnowledge: WordKnowledge = [:],
        studyOptions: StudyOptions = StudyOptions(),
        syncMetadata: SyncMetadata = SyncMetadata(),
        geminiAPIKey: String = "",
        geminiAPIKeys: [String]? = nil,
        gradingClient: AIGradingClient? = nil,
        chatClient: ChatLookupClient? = nil,
        apiKeyStore: APIKeyStore = KeychainAPIKeyStore(),
        userDataStore: UserDataStore = JSONUserDataStore(),
        srsService: SRSService = SRSService(),
        cardFactory: CardFactory = CardFactory(),
        cardLibraryService: CardLibraryService = CardLibraryService(),
        remoteSyncService: RemoteSyncService = RemoteSyncService(),
        progressService: LessonProgressService = LessonProgressService(),
        ocrGradingService: OCRGradingService = OCRGradingService()
    ) {
        self.courses = courses
        self.vocabularyCatalog = vocabularyCatalog
        self.decks = decks.isEmpty ? [Deck(name: "Default")] : decks
        self.cards = cards
        self.reviewLogs = reviewLogs
        self.attempts = attempts
        self.progressByLessonID = progressService.rebuild(courses: courses, attempts: attempts, existing: progressByLessonID)
        self.wordKnowledge = wordKnowledge
        self.studyOptions = studyOptions
        self.syncMetadata = syncMetadata
        self.geminiAPIKey = geminiAPIKey
        self.syncServerURLText = syncMetadata.serverBaseURLString
        self.syncAuthTokenText = apiKeyStore.loadSyncAuthToken()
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
        self.cardLibraryService = cardLibraryService
        self.remoteSyncService = remoteSyncService
        self.progressService = progressService
        self.ocrGradingService = ocrGradingService
        self.isInitializing = false
    }

    public func knownForms(for language: Language) -> Set<String> {
        Set((wordKnowledge[language.rawValue] ?? [:]).filter { $0.value.isKnown }.keys)
    }

    public func toggleKnownForm(_ key: String, language: Language) {
        let known = knownForms(for: language).contains(key)
        wordKnowledge[language.rawValue, default: [:]][key] = WordKnowledgeDecision(isKnown: !known)
    }

    public func nextVocabularyLesson(language: Language) -> Lesson? {
        courses.first { $0.language == language }?.units.flatMap(\.lessons).first {
            progressService.correctCount(lesson: $0, progress: progressByLessonID[$0.id]) < $0.exercises.count
        }
    }

    public func vocabularySuggestions(language: Language, level: CEFRLevel) -> [CoreWord] {
        vocabularyService.suggestedWords(language: language, level: level, catalog: vocabularyCatalog,
            lesson: nextVocabularyLesson(language: language), cards: cards, logs: reviewLogs, options: studyOptions)
    }

    /// Link existing cards without changing their ID, text, due date or review history.
    public func linkExistingVocabularyCards() {
        var updated = cards
        for i in updated.indices {
            guard let word = vocabularyService.legacyRecognition(updated[i], entries: vocabularyCatalog.entries) else { continue }
            // Ambiguous duplicate personal cards are kept independent.
            let candidates = updated.filter {
                vocabularyService.legacyRecognition($0, entries: vocabularyCatalog.entries)?.id == word.id
            }
            guard candidates.count == 1, !updated.contains(where: {
                $0.tags.contains(vocabularyService.tag(word)) && vocabularyService.mode(of: $0) == .recognition
            }) else { continue }
            updated[i].tags = Array(Set(updated[i].tags + [vocabularyService.tag(word), "vocab-mode:recognition", "vocabulary", word.level.rawValue])).sorted()
            updated[i].updatedAt = Date()
        }
        if updated != cards { cards = updated }
    }

    @discardableResult
    public func enrollVocabulary(_ words: [CoreWord], mode: VocabularyMode = .recognition) -> Int {
        var added = 0
        var updated = cards
        for word in words {
            if mode == .recognition {
                if updated.contains(where: { $0.tags.contains(vocabularyService.tag(word)) && vocabularyService.mode(of: $0) == .recognition }) { continue }
                let candidates = word.origin == "lesson" ? vocabularyCatalog.entries + [word] : vocabularyCatalog.entries
                let existing = updated.indices.filter { index in
                    vocabularyService.legacyRecognition(updated[index], entries: candidates)?.id == word.id
                }
                if existing.count == 1 {
                    let index = existing[0]
                    updated[index].tags = Array(Set(updated[index].tags + [vocabularyService.tag(word), "vocab-mode:recognition", "vocabulary", word.level.rawValue])).sorted()
                    updated[index].updatedAt = Date()
                    continue
                }
            }
            for candidate in vocabularyService.makeCards(word, mode: mode, deckID: defaultDeckID) {
                // Different retrieval directions deliberately coexist; same deterministic ID never duplicates.
                guard !updated.contains(where: { $0.id == candidate.id || ($0.tags.contains(vocabularyService.tag(word)) && vocabularyService.mode(of: $0) == mode && $0.front == candidate.front) }) else { continue }
                updated.append(candidate)
                added += 1
            }
        }
        if updated != cards { cards = updated }
        return added
    }

    public var dueCards: [Card] {
        srsService.dueCards(from: cards, reviewLogs: reviewLogs, options: studyOptions, decks: decks)
    }

    public var defaultDeckID: UUID? {
        decks.first?.id
    }

    public var allTags: [String] {
        cardLibraryService.allTags(in: cards)
    }

    public var reviewStats: ReviewStats {
        cardLibraryService.stats(cards: cards, logs: reviewLogs)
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
        var loadedUserData = (try? userDataStore.load()) ?? PersistedUserData()
        // Preserve v3 local decisions, only where no newer persisted decision exists.
        if let json = UserDefaults.standard.string(forKey: "lingograph.knownWordForms.v3"),
           let bytes = json.data(using: .utf8),
           let legacy = try? JSONDecoder().decode([String: Set<String>].self, from: bytes) {
            let old = legacy.mapValues { words in
                Dictionary(uniqueKeysWithValues: words.map {
                    ($0, WordKnowledgeDecision(isKnown: true, updatedAt: Date(timeIntervalSince1970: 0)))
                })
            }
            loadedUserData.wordKnowledge = WordKnowledgeService.merge(old, loadedUserData.wordKnowledge)
            if (try? userDataStore.save(loadedUserData)) != nil {
                UserDefaults.standard.removeObject(forKey: "lingograph.knownWordForms.v3")
            }
        }
        let courses: [Course]
        var loadError: String?
        do { courses = try Self.loadBundledCourses(bundle: bundle) }
        catch { courses = []; loadError = String(describing: error) }

        let store = AppStore(
            courses: courses,
            decks: loadedUserData.decks,
            cards: loadedUserData.cards,
            reviewLogs: loadedUserData.reviewLogs,
            attempts: loadedUserData.attempts,
            progressByLessonID: loadedUserData.progressByLessonID,
            wordKnowledge: loadedUserData.wordKnowledge,
            studyOptions: loadedUserData.studyOptions,
            syncMetadata: loadedUserData.syncMetadata,
            geminiAPIKey: apiKeyStore.loadGeminiAPIKey(),
            geminiAPIKeys: apiKeyStore.loadGeminiAPIKeys(),
            apiKeyStore: apiKeyStore,
            userDataStore: userDataStore
        )
        store.contentLoadError = loadError
        let sourceRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("content")
        do {
            store.vocabularyCatalog = try VocabularyCatalog.load(root: bundle.url(forResource: "content", withExtension: nil) ?? sourceRoot)
            store.linkExistingVocabularyCards()
        } catch {
            store.vocabularyLoadError = String(describing: error)
        }
        return store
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

    @discardableResult
    public func saveSyncSettings() -> Bool {
        do {
            let trimmedURL = syncServerURLText.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedToken = syncAuthTokenText.trimmingCharacters(in: .whitespacesAndNewlines)
            try apiKeyStore.saveSyncAuthToken(trimmedToken)
            syncMetadata.serverBaseURLString = trimmedURL
            syncServerURLText = trimmedURL
            syncAuthTokenText = trimmedToken

            try userDataStore.save(currentPersistedUserData())
            let persistedData = try userDataStore.load()
            guard persistedData.syncMetadata.serverBaseURLString == trimmedURL,
                  persistedData.syncMetadata.isEnabled == syncMetadata.isEnabled,
                  apiKeyStore.loadSyncAuthToken() == trimmedToken else {
                throw SyncSettingsPersistenceError.verificationFailed
            }
            syncStatusMessage = "同期設定を保存しました"
            return true
        } catch {
            syncStatusMessage = "同期設定の保存に失敗しました: \(error.localizedDescription)"
            return false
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
        targetLanguage: Language? = nil,
        explanationLanguage: ChatExplanationLanguage = .japanese
    ) async throws -> ChatLookupResult {
        if let mockChatClient {
            return try await mockChatClient.lookup(
                text,
                preferredLanguage: preferredLanguage,
                targetLanguage: targetLanguage,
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
                    targetLanguage: targetLanguage,
                    explanationLanguage: explanationLanguage
                )
            } catch {
                lastError = error
            }
        }

        throw lastError ?? GeminiClientError.missingAPIKey
    }

    @discardableResult
    public func createCards(
        from drafts: [CardDraft],
        source: CardSource,
        deckID: UUID? = nil,
        tags: [String] = []
    ) -> [Card] {
        let newCards = cardFactory.makeCards(
            from: drafts,
            source: source,
            deckID: deckID ?? defaultDeckID,
            tags: tags
        )
        return appendUniqueCards(newCards)
    }

    @discardableResult
    public func createManualCards(
        language: Language,
        front: String,
        back: String,
        deckID: UUID? = nil,
        tags: [String] = [],
        kind: CardKind = .basic,
        media: [MediaAttachment] = []
    ) -> [Card] {
        let newCards = cardFactory.makeManualCards(
            language: language,
            front: front,
            back: back,
            deckID: deckID ?? defaultDeckID,
            tags: tags,
            kind: kind,
            media: media
        )
        return appendUniqueCards(newCards)
    }

    @discardableResult
    public func appendUniqueCards(_ newCards: [Card]) -> [Card] {
        var updated = cards
        var unique: [Card] = []
        for var candidate in newCards {
            // Chat/manual cards retain their original contents; attach the standard ID only
            // on an unambiguous lemma and meaning match.
            if let word = vocabularyService.legacyRecognition(candidate, entries: vocabularyCatalog.entries) {
                let linked = vocabularyService.cards(for: word, in: updated)
                if !linked.isEmpty { continue }
                candidate.tags = Array(Set(candidate.tags + [vocabularyService.tag(word), "vocab-mode:recognition", "vocabulary", word.level.rawValue])).sorted()
                if let canonical = vocabularyService.makeCards(word, mode: .recognition, deckID: candidate.deckID).first {
                    candidate.id = canonical.id
                }
            }
            guard !updated.contains(where: { $0.id == candidate.id }),
                  cardFactory.duplicateCards(for: candidate, in: updated).isEmpty else { continue }
            updated.append(candidate)
            unique.append(candidate)
        }
        if updated != cards { cards = updated }
        return unique
    }

    public func updateCard(_ card: Card) {
        guard let index = cards.firstIndex(where: { $0.id == card.id }) else { return }
        var updated = card
        updated.updatedAt = Date()
        cards[index] = updated
    }

    public func createDeck(named name: String, parentID: UUID? = nil) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !decks.contains(where: { $0.name == trimmed }) else { return }
        decks.append(Deck(name: trimmed, parentID: parentID))
    }

    public func unknownVocabularyDeckName(for language: Language) -> String {
        "\(language.displayNameJa) 未知単語"
    }

    @discardableResult
    public func unknownVocabularyDeckID(for language: Language) -> UUID {
        let name = unknownVocabularyDeckName(for: language)
        if let existing = decks.first(where: { $0.name == name }) {
            return existing.id
        }
        let deck = Deck(name: name)
        decks.append(deck)
        return deck.id
    }

    public func updateDeck(_ deck: Deck) {
        guard let index = decks.firstIndex(where: { $0.id == deck.id }) else { return }
        var updated = deck
        updated.updatedAt = Date()
        decks[index] = updated
    }

    public func deckName(for id: UUID?) -> String {
        guard let id else { return "Default" }
        return decks.first(where: { $0.id == id })?.name ?? "Default"
    }

    public func filteredCards(query: CardSearchQuery) -> [Card] {
        cardLibraryService.filter(cards, query: query)
    }

    public func deleteCards(withIDs ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        let now = Date()
        let tombstones = cards
            .filter { ids.contains($0.id) }
            .map { SyncTombstone(entityKind: .card, entityID: $0.id.uuidString, deletedAt: now) }
        cards.removeAll { ids.contains($0.id) }
        reviewLogs.removeAll { ids.contains($0.cardID) }
        appendSyncTombstones(tombstones)
    }

    public func deleteCard(_ card: Card) {
        deleteCards(withIDs: [card.id])
    }

    public func review(card: Card, rating: ReviewRating) {
        guard let index = cards.firstIndex(where: { $0.id == card.id }) else { return }
        let outcome = srsService.review(card: cards[index], rating: rating, options: studyOptions)
        var updatedCard = outcome.card
        updatedCard.updatedAt = Date()
        cards[index] = updatedCard
        reviewLogs.append(outcome.log)
    }

    public func synchronizeNow() async {
        guard !isSyncing else { return }
        isSyncing = true
        syncStatusMessage = "同期中..."
        defer { isSyncing = false }
        do {
            let localData = currentPersistedUserData()
            let syncedData = try await remoteSyncService.synchronize(
                localData,
                serverBaseURLString: syncMetadata.serverBaseURLString,
                authToken: apiKeyStore.loadSyncAuthToken()
            )
            applySyncedUserData(syncedData)
            syncStatusMessage = "同期しました"
        } catch {
            syncMetadata.lastErrorMessage = error.localizedDescription
            syncStatusMessage = "同期に失敗しました: \(error.localizedDescription)"
        }
    }

    public func synchronizeIfEnabled() async {
        guard syncMetadata.isEnabled else { return }
        await synchronizeNow()
    }

    public func exportCardsJSON() throws -> String {
        try cardLibraryService.exportCardsJSON(cards)
    }

    public func importCardsJSON(_ text: String) throws -> Int {
        appendUniqueCards(try cardLibraryService.importCardsJSON(text)).count
    }

    public func exportCardsCSV() -> String {
        cardLibraryService.exportCardsCSV(cards, decks: decks)
    }

    public func importCardsCSV(_ text: String) -> Int {
        let imported = cardLibraryService.importCardsCSV(text, defaultDeckID: defaultDeckID)
        return appendUniqueCards(imported).count
    }

    private func persistUserData() {
        guard !isInitializing else { return }
        do {
            try userDataStore.save(currentPersistedUserData())
        } catch {
            settingsMessage = "学習データの保存に失敗しました: \(error.localizedDescription)"
        }
    }

    private func currentPersistedUserData() -> PersistedUserData {
        PersistedUserData(
            decks: decks,
            cards: cards,
            reviewLogs: reviewLogs,
            attempts: attempts,
            progressByLessonID: progressByLessonID,
            studyOptions: studyOptions,
            syncMetadata: syncMetadata,
            syncTombstones: (try? userDataStore.load())?.syncTombstones ?? [],
            wordKnowledge: wordKnowledge
        )
    }

    private func appendSyncTombstones(_ tombstones: [SyncTombstone]) {
        guard !tombstones.isEmpty else { return }
        let existing = (try? userDataStore.load())?.syncTombstones ?? []
        let merged = Dictionary(grouping: existing + tombstones, by: \.id)
            .compactMap { $0.value.max { $0.deletedAt < $1.deletedAt } }
        do {
            var data = currentPersistedUserData()
            data.syncTombstones = merged
            try userDataStore.save(data)
        } catch {
            settingsMessage = "削除同期情報の保存に失敗しました: \(error.localizedDescription)"
        }
    }

    private func applySyncedUserData(_ data: PersistedUserData) {
        isInitializing = true
        decks = data.decks.isEmpty ? decks : data.decks
        cards = data.cards
        reviewLogs = data.reviewLogs
        attempts = data.attempts
        progressByLessonID = progressService.rebuild(courses: courses, attempts: data.attempts, existing: data.progressByLessonID)
        wordKnowledge = WordKnowledgeService.merge(wordKnowledge, data.wordKnowledge)
        linkExistingVocabularyCards()
        studyOptions = data.studyOptions
        syncMetadata = data.syncMetadata
        isInitializing = false
        persistUserData()
    }

    private static func loadBundledCourses(bundle: Bundle) throws -> [Course] {
        let loader = ContentLoader()
        if let contentURL = bundle.url(forResource: "content", withExtension: nil) {
            let courses = try loader.loadContent(rootURL: contentURL)
            guard courses.allSatisfy({ !$0.units.isEmpty }) else {
                throw ContentLoaderError.missingContentDirectory(contentURL)
            }
            return courses
        }
        let sourceRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let url = sourceRoot.appendingPathComponent("content")
        let courses = try loader.loadContent(rootURL: url)
        guard courses.allSatisfy({ !$0.units.isEmpty }) else {
            throw ContentLoaderError.missingContentDirectory(url)
        }
        return courses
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
