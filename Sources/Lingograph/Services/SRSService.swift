import Foundation

public struct ReviewOutcome: Equatable, Sendable {
    public var card: Card
    public var log: ReviewLog
}

public struct SRSService: Sendable {
    public init() {}

    public func review(card: Card, rating: ReviewRating, reviewedAt: Date = Date()) -> ReviewOutcome {
        var updated = card
        let previousInterval = card.intervalDays

        switch rating {
        case .again:
            updated.intervalDays = 0
            updated.easeFactor = max(1.3, card.easeFactor - 0.2)
            updated.lapses += 1
            updated.dueAt = reviewedAt.addingTimeInterval(10 * 60)
        case .hard:
            updated.intervalDays = max(1, Int(Double(max(1, previousInterval)) * 1.2))
            updated.easeFactor = max(1.3, card.easeFactor - 0.15)
            updated.dueAt = Calendar.current.date(byAdding: .day, value: updated.intervalDays, to: reviewedAt) ?? reviewedAt
        case .good:
            updated.intervalDays = previousInterval == 0 ? 1 : max(1, Int(Double(previousInterval) * card.easeFactor))
            updated.dueAt = Calendar.current.date(byAdding: .day, value: updated.intervalDays, to: reviewedAt) ?? reviewedAt
        case .easy:
            updated.intervalDays = previousInterval == 0 ? 4 : max(2, Int(Double(previousInterval) * (card.easeFactor + 0.3)))
            updated.easeFactor = card.easeFactor + 0.15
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
        cards.filter { $0.dueAt <= date }
    }
}
