import Foundation

public struct CardFactory: Sendable {
    public init() {}

    public func makeCards(from drafts: [CardDraft], source: CardSource, now: Date = Date()) -> [Card] {
        drafts.map {
            Card(
                language: $0.language,
                front: $0.front,
                back: $0.back,
                source: source,
                createdAt: now,
                intervalDays: 0,
                easeFactor: 2.5,
                dueAt: now,
                lapses: 0
            )
        }
    }

    public func makeCard(from vocabulary: VocabularyItem, source: CardSource, now: Date = Date()) -> Card {
        let readingLine = vocabulary.reading.map { "\($0)\n" } ?? ""
        let exampleReadingLine = vocabulary.exampleReading.map { "\($0)\n" } ?? ""
        return Card(
            language: vocabulary.language,
            front: vocabulary.term,
            back: "\(readingLine)\(vocabulary.meaningJa)\n\(vocabulary.example)\n\(exampleReadingLine)\(vocabulary.exampleTranslationJa)",
            source: source,
            createdAt: now,
            dueAt: now
        )
    }
}
