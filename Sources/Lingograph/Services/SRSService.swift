import Foundation

public struct ReviewOutcome: Equatable, Sendable {
    public var card: Card
    public var log: ReviewLog
}

public struct SRSService: Sendable {
    public init() {}

    public func review(
        card: Card,
        rating: ReviewRating,
        reviewedAt: Date = Date(),
        options: StudyOptions = StudyOptions()
    ) -> ReviewOutcome {
        var updated = card
        let previousInterval = card.intervalDays

        switch rating {
        case .again:
            updated.intervalDays = 0
            updated.easeFactor = max(1.3, card.easeFactor - 0.2)
            updated.lapses += 1
            updated.state = card.state == .new ? .learning : .relearning
            let minutes = card.state == .new ? options.learningAgainMinutes : options.relearningAgainMinutes
            updated.dueAt = reviewedAt.addingTimeInterval(TimeInterval(minutes * 60))
        case .hard:
            updated.intervalDays = max(1, Int(Double(max(1, previousInterval)) * 1.2))
            updated.easeFactor = max(1.3, card.easeFactor - 0.15)
            updated.state = .review
            updated.dueAt = Calendar.current.date(byAdding: .day, value: updated.intervalDays, to: reviewedAt) ?? reviewedAt
        case .good:
            updated.intervalDays = previousInterval == 0 ? 1 : max(1, Int(Double(previousInterval) * card.easeFactor))
            updated.state = .review
            updated.dueAt = Calendar.current.date(byAdding: .day, value: updated.intervalDays, to: reviewedAt) ?? reviewedAt
        case .easy:
            updated.intervalDays = previousInterval == 0 ? 4 : max(2, Int(Double(previousInterval) * (card.easeFactor + 0.3)))
            updated.easeFactor = card.easeFactor + 0.15
            updated.state = .review
            updated.dueAt = Calendar.current.date(byAdding: .day, value: updated.intervalDays, to: reviewedAt) ?? reviewedAt
        }

        let log = ReviewLog(
            cardID: card.id,
            rating: rating,
            reviewedAt: reviewedAt,
            previousIntervalDays: previousInterval,
            newIntervalDays: updated.intervalDays,
            nextReviewAt: updated.dueAt
        )
        return ReviewOutcome(card: updated, log: log)
    }

    public func dueCards(from cards: [Card], at date: Date = Date()) -> [Card] {
        cards
            .filter { $0.dueAt <= date }
            .sorted { lhs, rhs in
                if lhs.dueAt == rhs.dueAt {
                    return lhs.createdAt < rhs.createdAt
                }
                return lhs.dueAt < rhs.dueAt
            }
    }

    public func dueCards(
        from cards: [Card],
        reviewLogs: [ReviewLog],
        options: StudyOptions,
        decks: [Deck] = [],
        at date: Date = Date(),
        calendar: Calendar = .current
    ) -> [Card] {
        let due = dueCards(from: cards, at: date)
        let decksByID = Dictionary(uniqueKeysWithValues: decks.map { ($0.id, $0) })
        let startOfDay = calendar.startOfDay(for: date)
        let todaysLogs = reviewLogs.filter { $0.reviewedAt >= startOfDay && $0.reviewedAt <= date }
        // A card's first-ever review consumes a new-card slot even after its state changes.
        let firstReviews = Dictionary(grouping: reviewLogs.filter { $0.reviewedAt <= date }, by: \.cardID)
            .compactMapValues { $0.map(\.reviewedAt).min() }
        let newIDs = Set(firstReviews.filter { $0.value >= startOfDay }.map(\.key))
        let newReviewedToday = newIDs.count
        let cardDecks = Dictionary(uniqueKeysWithValues: cards.compactMap { card in
            card.deckID.map { (card.id, $0) }
        })
        var consumedNewByDeck: [UUID: Int] = [:]
        var consumedReviewByDeck: [UUID: Int] = [:]
        for cardID in newIDs {
            if let deck = cardDecks[cardID] { consumedNewByDeck[deck, default: 0] += 1 }
        }
        for log in todaysLogs {
            if let deck = cardDecks[log.cardID] { consumedReviewByDeck[deck, default: 0] += 1 }
        }
        let reviewCountLeft = max(0, options.dailyReviewLimit - todaysLogs.count)
        let newCountLeft = max(0, options.dailyNewLimit - newReviewedToday)

        var newCount = 0
        var reviewCount = 0
        var newCountByDeck = consumedNewByDeck
        var reviewCountByDeck = consumedReviewByDeck
        // Prioritize scheduled reviews over new material when the daily budget is scarce.
        return (due.filter { $0.state != .new } + due.filter { $0.state == .new }).filter { card in
            let deckNewLimit = card.deckID.flatMap { decksByID[$0]?.dailyNewLimit } ?? options.dailyNewLimit
            let deckReviewLimit = card.deckID.flatMap { decksByID[$0]?.dailyReviewLimit } ?? options.dailyReviewLimit
            let deckNewCount = card.deckID.flatMap { newCountByDeck[$0] } ?? 0
            let deckReviewCount = card.deckID.flatMap { reviewCountByDeck[$0] } ?? 0
            if card.state == .new {
                guard newCount < newCountLeft,
                      reviewCount < reviewCountLeft,
                      deckNewCount < deckNewLimit,
                      deckReviewCount < deckReviewLimit else { return false }
                newCount += 1
                reviewCount += 1
                if let deckID = card.deckID {
                    newCountByDeck[deckID, default: 0] += 1
                    reviewCountByDeck[deckID, default: 0] += 1
                }
                return true
            }
            guard reviewCount < reviewCountLeft,
                  deckReviewCount < deckReviewLimit else { return false }
            reviewCount += 1
            if let deckID = card.deckID {
                reviewCountByDeck[deckID, default: 0] += 1
            }
            return true
        }
    }
}
