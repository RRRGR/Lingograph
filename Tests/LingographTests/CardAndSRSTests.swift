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
