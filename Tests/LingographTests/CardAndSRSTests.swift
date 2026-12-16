import XCTest
@testable import Lingograph

final class CardAndSRSTests: XCTestCase {
    func testCreatesCardsFromChatResult() {
        let chat = ChatLookupResult(
            input: "Hej",
            meaningJa: "あいさつ",
            translationJa: "こんにちは",
            example: "Hej, Sara.",
            exampleTranslationJa: "こんにちは、サラ。",
            nuanceJa: "日常的です。",
            detectedLanguage: .swedish,
            cardCandidates: [
                CardDraft(front: "Hej", back: "こんにちは", language: .swedish)
            ]
        )
        let now = Date(timeIntervalSince1970: 100)
        let cards = CardFactory().makeCards(from: chat.cardCandidates, source: .chat(query: chat.input), now: now)

        XCTAssertEqual(cards.count, 1)
        XCTAssertEqual(cards[0].front, "Hej")
        XCTAssertEqual(cards[0].language, .swedish)
        XCTAssertEqual(cards[0].dueAt, now)
    }

    func testCreatesEnglishCardsFromChatResult() {
        let chat = ChatLookupResult(
            input: "take off",
            meaningJa: "離陸する、脱ぐ、急に成功する",
            translationJa: "離陸する",
            example: "The plane will take off soon.",
            exampleTranslationJa: "飛行機はまもなく離陸します。",
            nuanceJa: "文脈で意味が変わる句動詞。",
            detectedLanguage: .english,
            cardCandidates: [
                CardDraft(front: "take off", back: "離陸する / 脱ぐ / 急に成功する", language: .english)
            ]
        )
        let now = Date(timeIntervalSince1970: 200)
        let cards = CardFactory().makeCards(from: chat.cardCandidates, source: .chat(query: chat.input), now: now)

        XCTAssertEqual(cards.count, 1)
        XCTAssertEqual(cards[0].front, "take off")
        XCTAssertEqual(cards[0].language, .english)
        XCTAssertEqual(cards[0].dueAt, now)
    }

    @MainActor
    func testAppStoreCreateCardsAppendsAndPersistsChatCards() throws {
        let userDataStore = RecordingUserDataStore()
        let store = AppStore(userDataStore: userDataStore)
        let drafts = [
            CardDraft(front: "take off", back: "離陸する", language: .english),
            CardDraft(front: "run into", back: "偶然会う", language: .english)
        ]

        let cards = store.createCards(from: drafts, source: .chat(query: "phrasal verbs"))

        XCTAssertEqual(cards.count, 2)
        XCTAssertEqual(store.cards.count, 2)
        XCTAssertEqual(store.cards.map(\.front), ["take off", "run into"])
        XCTAssertEqual(userDataStore.savedData?.cards.count, 2)
    }

    @MainActor
    func testChatCardsCanDefaultToDetectedLanguageUnknownVocabularyDeck() {
        let store = AppStore()
        let deckID = store.unknownVocabularyDeckID(for: .swedish)
        let cards = store.createCards(
            from: [CardDraft(front: "Hej", back: "こんにちは", language: .swedish)],
            source: .chat(query: "Hej"),
            deckID: deckID
        )

        XCTAssertEqual(store.deckName(for: deckID), "スウェーデン語 未知単語")
        XCTAssertEqual(cards.first?.deckID, deckID)
        XCTAssertEqual(store.unknownVocabularyDeckID(for: .swedish), deckID)
    }

    @MainActor
    func testAppStoreDeleteCardRemovesCardAndReviewLogs() throws {
        let userDataStore = RecordingUserDataStore()
        let firstCard = Card(language: .english, front: "take off", back: "離陸する", source: .manual)
        let secondCard = Card(language: .german, front: "Hallo", back: "こんにちは", source: .manual)
        let firstLog = ReviewLog(
            cardID: firstCard.id,
            rating: .good,
            reviewedAt: Date(timeIntervalSince1970: 1),
            previousIntervalDays: 0,
            newIntervalDays: 1,
            nextReviewAt: Date(timeIntervalSince1970: 2)
        )
        let secondLog = ReviewLog(
            cardID: secondCard.id,
            rating: .good,
            reviewedAt: Date(timeIntervalSince1970: 1),
            previousIntervalDays: 0,
            newIntervalDays: 1,
            nextReviewAt: Date(timeIntervalSince1970: 2)
        )
        let store = AppStore(
            cards: [firstCard, secondCard],
            reviewLogs: [firstLog, secondLog],
            userDataStore: userDataStore
        )

        store.deleteCard(firstCard)

        XCTAssertEqual(store.cards, [secondCard])
        XCTAssertEqual(store.reviewLogs, [secondLog])
        XCTAssertEqual(userDataStore.savedData?.cards, [secondCard])
    }

    func testDailyNewLimitCountsFirstReviewAfterCardStateChanges() {
        let now = Date(timeIntervalSince1970: 10000)
        let first = Card(language: .german, front: "Buch", back: "本", source: .manual, createdAt: now, dueAt: now)
        let second = Card(language: .german, front: "Tisch", back: "机", source: .manual, createdAt: now, dueAt: now)
        let service = SRSService()
        let reviewed = service.review(card: first, rating: .good, reviewedAt: now)
        XCTAssertTrue(service.dueCards(from: [reviewed.card, second], reviewLogs: [reviewed.log],
            options: StudyOptions(dailyNewLimit: 1), at: now).isEmpty)
    }

    func testNewCardGoodReviewSchedulesNextDayAndCreatesLog() {
        let now = Date(timeIntervalSince1970: 1_000)
        let card = Card(language: .german, front: "Hallo", back: "こんにちは", source: .manual, createdAt: now, dueAt: now)
        let outcome = SRSService().review(card: card, rating: .good, reviewedAt: now)

        XCTAssertEqual(outcome.card.intervalDays, 1)
        XCTAssertEqual(outcome.log.previousIntervalDays, 0)
        XCTAssertEqual(outcome.log.newIntervalDays, 1)
        XCTAssertEqual(outcome.log.cardID, card.id)
        XCTAssertGreaterThan(outcome.log.nextReviewAt, now)
    }

    func testIncorrectReviewResetsIntervalAndIncrementsLapses() {
        let now = Date(timeIntervalSince1970: 2_000)
        let card = Card(
            language: .korean,
            front: "안녕하세요",
            back: "こんにちは",
            source: .manual,
            createdAt: now,
            intervalDays: 7,
            easeFactor: 2.5,
            dueAt: now,
            lapses: 0
        )

        let outcome = SRSService().review(card: card, rating: .again, reviewedAt: now)

        XCTAssertEqual(outcome.card.intervalDays, 0)
        XCTAssertEqual(outcome.card.lapses, 1)
        XCTAssertLessThan(outcome.card.dueAt.timeIntervalSince(now), 60 * 60)
    }

    func testEasyReviewIncreasesIntervalAndEase() {
        let now = Date(timeIntervalSince1970: 3_000)
        let card = Card(
            language: .cantonese,
            front: "你好",
            back: "こんにちは",
            source: .manual,
            createdAt: now,
            intervalDays: 2,
            easeFactor: 2.5,
            dueAt: now
        )

        let outcome = SRSService().review(card: card, rating: .easy, reviewedAt: now)

        XCTAssertGreaterThan(outcome.card.intervalDays, card.intervalDays)
        XCTAssertGreaterThan(outcome.card.easeFactor, card.easeFactor)
    }

    func testManualReverseCardCreatesTwoDirectionsWithTagsAndDeck() {
        let deckID = UUID()
        let cards = CardFactory().makeManualCards(
            language: .german,
            front: "Hallo",
            back: "こんにちは",
            deckID: deckID,
            tags: ["greeting, A0"],
            kind: .reverse
        )

        XCTAssertEqual(cards.count, 2)
        XCTAssertEqual(cards.map(\.front), ["Hallo", "こんにちは"])
        XCTAssertEqual(cards.map(\.deckID), [deckID, deckID])
        XCTAssertEqual(cards[0].tags, ["greeting", "a0"])
        XCTAssertEqual(cards[1].kind, .reverse)
    }

    func testManualClozeCardExpandsClozePrompt() {
        let cards = CardFactory().makeManualCards(
            language: .swedish,
            front: "Jag {{c1::heter}} Sara.",
            back: "I am called Sara.",
            deckID: nil,
            tags: [],
            kind: .cloze
        )

        XCTAssertEqual(cards.count, 1)
        XCTAssertEqual(cards[0].front, "Jag [...] Sara.")
        XCTAssertTrue(cards[0].back.contains("heter"))
        XCTAssertEqual(cards[0].kind, .cloze)
    }

    @MainActor
    func testAppStoreSkipsDuplicateCards() {
        let store = AppStore()

        let first = store.createManualCards(
            language: .english,
            front: "take off",
            back: "離陸する",
            kind: .basic
        )
        let second = store.createManualCards(
            language: .english,
            front: " take off ",
            back: "離陸する",
            kind: .basic
        )

        XCTAssertEqual(first.count, 1)
        XCTAssertEqual(second.count, 0)
        XCTAssertEqual(store.cards.count, 1)
    }

    func testDueCardsRespectDailyLimitsAndSortByDueDate() {
        let now = Date(timeIntervalSince1970: 10_000)
        let olderDue = now.addingTimeInterval(-200)
        let newerDue = now.addingTimeInterval(-100)
        let cards = [
            Card(language: .english, front: "b", back: "B", source: .manual, dueAt: newerDue),
            Card(language: .english, front: "a", back: "A", source: .manual, dueAt: olderDue),
            Card(language: .english, front: "c", back: "C", source: .manual, dueAt: now)
        ]

        let due = SRSService().dueCards(
            from: cards,
            reviewLogs: [],
            options: StudyOptions(dailyNewLimit: 2, dailyReviewLimit: 10),
            at: now
        )

        XCTAssertEqual(due.map(\.front), ["a", "b"])
    }

    func testDueCardsRespectDeckDailyLimits() {
        let deck = Deck(name: "Small", dailyNewLimit: 1, dailyReviewLimit: 1)
        let cards = [
            Card(deckID: deck.id, language: .english, front: "a", back: "A", source: .manual),
            Card(deckID: deck.id, language: .english, front: "b", back: "B", source: .manual)
        ]

        let due = SRSService().dueCards(
            from: cards,
            reviewLogs: [],
            options: StudyOptions(dailyNewLimit: 20, dailyReviewLimit: 100),
            decks: [deck]
        )

        XCTAssertEqual(due.count, 1)
    }

    func testCardLibraryFiltersSortsAndReportsStats() {
        let deckID = UUID()
        let reviewed = Card(
            deckID: deckID,
            language: .german,
            front: "Hallo",
            back: "こんにちは",
            source: .manual,
            tags: ["greeting"],
            intervalDays: 2,
            state: .review
        )
        let newCard = Card(
            language: .swedish,
            front: "Hej",
            back: "こんにちは",
            source: .manual,
            tags: ["greeting"],
            state: .new
        )
        let service = CardLibraryService()

        let filtered = service.filter([newCard, reviewed], query: CardSearchQuery(text: "hall", deckID: deckID))
        let stats = service.stats(
            cards: [reviewed, newCard],
            logs: [
                ReviewLog(
                    cardID: reviewed.id,
                    rating: .good,
                    reviewedAt: Date(),
                    previousIntervalDays: 1,
                    newIntervalDays: 2,
                    nextReviewAt: Date()
                )
            ]
        )

        XCTAssertEqual(filtered, [reviewed])
        XCTAssertEqual(stats.totalCards, 2)
        XCTAssertEqual(stats.newCards, 1)
        XCTAssertEqual(stats.correctRate, 1)
    }

    func testCSVImportExportRoundTripsBasicCards() {
        let deck = Deck(name: "German")
        let card = Card(
            deckID: deck.id,
            language: .german,
            front: "Hallo",
            back: "こんにちは",
            source: .manual,
            tags: ["greeting"]
        )
        let service = CardLibraryService()

        let csv = service.exportCardsCSV([card], decks: [deck])
        let imported = service.importCardsCSV(csv, defaultDeckID: deck.id, defaultLanguage: .german)

        XCTAssertEqual(imported.count, 1)
        XCTAssertEqual(imported[0].front, "Hallo")
        XCTAssertEqual(imported[0].tags, ["greeting"])
    }
}

private final class RecordingUserDataStore: UserDataStore, @unchecked Sendable {
    var savedData: PersistedUserData?

    func load() throws -> PersistedUserData {
        PersistedUserData()
    }

    func save(_ data: PersistedUserData) throws {
        savedData = data
    }
}

extension CardAndSRSTests {
    private func sampleCoreWord() -> CoreWord {
        CoreWord(id: "finnish.kirja.book", language: .finnish, level: .a1, lemma: "kirja",
                 partOfSpeech: "noun", senseId: "book", meaningJa: "本",
                 forms: [CoreWordForm(display: "kirjaa", features: "部分格")],
                 usageJa: "lukea kirjaa", example: "Luen kirjaa.", exampleTranslationJa: "本を読んでいます。",
                 reading: nil, exampleReading: nil, editorialOrder: 1, reviewStatus: "ai_draft", origin: "original")
    }

    func testCoreVocabularyCatalogLoadsAllFiveLanguages() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("content")
        let catalog = try VocabularyCatalog.load(root: root)
        XCTAssertEqual(catalog.entries.count, 775)
        XCTAssertEqual(catalog.ranks.count, 188)
        XCTAssertTrue(catalog.entries.allSatisfy { $0.reviewStatus == "ai_draft" })
        XCTAssertEqual(catalog.entries.filter { $0.editorialReview?.status == "ai_editorial_screening" }.count, 250)
        XCTAssertEqual(catalog.entries.filter { $0.selection?.batch == "v6-01" && $0.editorialReview == nil }.count, 125)
        XCTAssertEqual(catalog.entries.filter { $0.selection?.batch == "v6-02" && $0.editorialReview == nil }.count, 150)
        XCTAssertEqual(catalog.entries.filter { $0.selection?.batch == "v6-03" && $0.editorialReview == nil }.count, 250)
        for language in Language.courseLanguages {
            XCTAssertEqual(catalog.entries.filter { $0.language == language && $0.level.sortIndex <= CEFRLevel.a1.sortIndex }.count, 125)
        }
        XCTAssertEqual(catalog.entries.filter { !($0.editorialReview?.references.isEmpty ?? true) }.count, 9)
        XCTAssertNil(sampleCoreWord().editorialReview)
        XCTAssertNil(sampleCoreWord().forms.first?.morphology)
        let book = try XCTUnwrap(catalog.entries.first { $0.id == "german.buch.book" })
        XCTAssertEqual(book.lexicalFeatures?["gender"], "neuter")
        XCTAssertEqual(book.forms.first?.morphology?.analyses.first?.number, "plural")
        XCTAssertEqual(catalog.entries.filter { $0.selection == nil }.flatMap(\.forms).filter { $0.morphology?.status == "mapped" }.count, 352)
        XCTAssertTrue(catalog.entries.filter { $0.selection != nil }.flatMap(\.forms).allSatisfy { $0.morphology?.status == "mapped" })
        XCTAssertEqual(Set(catalog.entries.map(\.language)), Set(Language.courseLanguages))
        XCTAssertTrue(catalog.entries.filter { $0.language == .cantonese }.allSatisfy { $0.reading != nil })
    }

    func testVocabularyModesHaveStableDistinctIDsAndSharedWordTag() {
        let service = VocabularyService(), word = sampleCoreWord()
        let cards = VocabularyMode.allCases.flatMap { service.makeCards(word, mode: $0, deckID: nil) }
        XCTAssertEqual(cards.count, 4)
        XCTAssertEqual(Set(cards.map(\.id)).count, 4)
        XCTAssertTrue(cards.allSatisfy { $0.tags.contains(service.tag(word)) })
        XCTAssertEqual(cards.first?.id, service.makeCards(word, mode: .recognition, deckID: UUID()).first?.id)
    }

    func testVocabularyDoesNotLinkDifferentSensesOrInflectedRecognition() {
        let service = VocabularyService(), word = sampleCoreWord()
        let wrong = Card(language: .finnish, front: "kirja", back: "雑誌", source: .manual)
        let form = Card(language: .finnish, front: "kirjaa", back: "本", source: .manual)
        let right = Card(language: .finnish, front: "kirja", back: "本", source: .manual)
        XCTAssertNil(service.legacyRecognition(wrong, entries: [word]))
        XCTAssertNil(service.legacyRecognition(form, entries: [word]))
        XCTAssertEqual(service.legacyRecognition(right, entries: [word])?.id, word.id)
        var ambiguous = word
        ambiguous.id = "another-sense"
        XCTAssertNil(service.legacyRecognition(right, entries: [word, ambiguous]))
    }

    @MainActor
    func testVocabularyEnrollmentPreservesExistingCardAndDoesNotDuplicate() {
        let word = sampleCoreWord()
        let old = Card(language: .finnish, front: "kirja", back: "本", source: .chat(query: "kirja"),
                       intervalDays: 14, state: .review)
        let store = AppStore(vocabularyCatalog: VocabularyCatalog(entries: [word]), cards: [old],
                             userDataStore: RecordingUserDataStore())
        store.linkExistingVocabularyCards()
        XCTAssertEqual(store.cards.first?.id, old.id)
        XCTAssertEqual(store.cards.first?.intervalDays, 14)
        XCTAssertEqual(store.enrollVocabulary([word]), 0)
        XCTAssertEqual(store.enrollVocabulary([word], mode: .production), 1)
        XCTAssertEqual(store.enrollVocabulary([word], mode: .production), 0)
        XCTAssertEqual(store.cards.count, 2)
    }

    func testVocabularyRecommendationsRespectPendingNewCards() {
        let service = VocabularyService(), word = sampleCoreWord()
        let catalog = VocabularyCatalog(entries: [word])
        let now = Date(timeIntervalSince1970: 1000)
        let suggestions = service.suggestedWords(language: .finnish, level: .a1, catalog: catalog, lesson: nil,
             cards: [], logs: [], options: StudyOptions(dailyNewLimit: 1), now: now)
        XCTAssertEqual(suggestions.map(\.id), [word.id])
        let pending = service.makeCards(word, mode: .listening, deckID: nil, now: now)
        XCTAssertTrue(service.suggestedWords(language: .finnish, level: .a1, catalog: catalog, lesson: nil,
             cards: pending, logs: [], options: StudyOptions(dailyNewLimit: 1), now: now).isEmpty)
    }
}

extension CardAndSRSTests {
    func testPreviewRechecksCapacityAndDeduplicatesWords() {
        let service = VocabularyService(), word = sampleCoreWord()
        var other = word
        other.id = "finnish.other"
        var foreign = word
        foreign.id = "german.other"
        foreign.language = .german
        let options = StudyOptions(dailyNewLimit: 2)
        let now = Date(timeIntervalSince1970: 1000)
        let candidates = service.previewCandidates([word, word, foreign, other], language: .finnish,
            cards: [], logs: [], options: options, now: now)
        XCTAssertEqual(candidates.map(\.id), [word.id, other.id])
        let pending = service.makeCards(word, mode: .recognition, deckID: nil, now: now)
        let rechecked = service.previewCandidates(candidates, language: .finnish,
            cards: pending, logs: [], options: options, now: now)
        XCTAssertEqual(rechecked.map(\.id), [other.id])
        XCTAssertTrue(service.previewCandidates(candidates, language: .finnish,
            cards: pending, logs: [], options: StudyOptions(dailyNewLimit: 1), now: now).isEmpty)
    }
}
