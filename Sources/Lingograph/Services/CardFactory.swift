import Foundation

public struct CardFactory: Sendable {
    public init() {}

    public func makeCards(
        from drafts: [CardDraft],
        source: CardSource,
        deckID: UUID? = nil,
        tags: [String] = [],
        now: Date = Date()
    ) -> [Card] {
        drafts.map {
            Card(
                deckID: deckID,
                language: $0.language,
                front: $0.front,
                back: $0.back,
                source: source,
                tags: normalizedTags(tags),
                createdAt: now,
                intervalDays: 0,
                easeFactor: 2.5,
                dueAt: now,
                lapses: 0,
                state: .new
            )
        }
    }

    public func makeCard(
        from vocabulary: VocabularyItem,
        source: CardSource,
        deckID: UUID? = nil,
        tags: [String] = [],
        now: Date = Date()
    ) -> Card {
        let readingLine = vocabulary.reading.map { "\($0)\n" } ?? ""
        let exampleReadingLine = vocabulary.exampleReading.map { "\($0)\n" } ?? ""
        return Card(
            deckID: deckID,
            language: vocabulary.language,
            front: vocabulary.term,
            back: "\(readingLine)\(vocabulary.meaningJa)\n\(vocabulary.example)\n\(exampleReadingLine)\(vocabulary.exampleTranslationJa)",
            source: source,
            tags: normalizedTags(tags),
            createdAt: now,
            dueAt: now
        )
    }

    public func makeManualCards(
        language: Language,
        front: String,
        back: String,
        deckID: UUID?,
        tags: [String],
        kind: CardKind,
        media: [MediaAttachment] = [],
        now: Date = Date()
    ) -> [Card] {
        let note = Note(
            language: language,
            fields: ["front": front, "back": back],
            tags: normalizedTags(tags),
            createdAt: now
        )
        switch kind {
        case .basic:
            return [
                Card(
                    noteID: note.id,
                    deckID: deckID,
                    language: language,
                    front: front,
                    back: back,
                    source: .manual,
                    kind: .basic,
                    tags: note.tags,
                    media: media,
                    createdAt: now,
                    dueAt: now
                )
            ]
        case .reverse:
            return [
                Card(
                    noteID: note.id,
                    deckID: deckID,
                    language: language,
                    front: front,
                    back: back,
                    source: .manual,
                    kind: .basic,
                    tags: note.tags,
                    media: media,
                    createdAt: now,
                    dueAt: now
                ),
                Card(
                    noteID: note.id,
                    deckID: deckID,
                    language: language,
                    front: back,
                    back: front,
                    source: .manual,
                    kind: .reverse,
                    tags: note.tags,
                    media: media,
                    createdAt: now,
                    dueAt: now
                )
            ]
        case .cloze:
            let clozes = clozeCards(from: front, back: back, language: language, noteID: note.id, deckID: deckID, tags: note.tags, media: media, now: now)
            return clozes.isEmpty ? [
                Card(
                    noteID: note.id,
                    deckID: deckID,
                    language: language,
                    front: front,
                    back: back,
                    source: .manual,
                    kind: .cloze,
                    tags: note.tags,
                    media: media,
                    createdAt: now,
                    dueAt: now
                )
            ] : clozes
        }
    }

    public func duplicateCards(for candidate: Card, in existingCards: [Card]) -> [Card] {
        existingCards.filter {
            $0.language == candidate.language
                && VocabularyService().mode(of: $0) == VocabularyService().mode(of: candidate)
                && VocabularyService.spelling($0.front, language: candidate.language) == VocabularyService.spelling(candidate.front, language: candidate.language)
                && comparableText($0.back) == comparableText(candidate.back)
        }
    }

    public func normalizedTags(_ tags: [String]) -> [String] {
        var seen: Set<String> = []
        return tags
            .flatMap { $0.components(separatedBy: CharacterSet(charactersIn: ", ")) }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }
            .filter { seen.insert($0).inserted }
    }

    private func comparableText(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private func clozeCards(
        from front: String,
        back: String,
        language: Language,
        noteID: UUID,
        deckID: UUID?,
        tags: [String],
        media: [MediaAttachment],
        now: Date
    ) -> [Card] {
        let pattern = #"\{\{c\d+::([^}]+)\}\}"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(front.startIndex..<front.endIndex, in: front)
        let matches = regex.matches(in: front, range: range)
        return matches.compactMap { match in
            guard let clozeRange = Range(match.range(at: 1), in: front),
                  let fullRange = Range(match.range(at: 0), in: front) else {
                return nil
            }
            var prompt = front
            prompt.replaceSubrange(fullRange, with: "[...]")
            let answer = String(front[clozeRange])
            return Card(
                noteID: noteID,
                deckID: deckID,
                language: language,
                front: prompt,
                back: back.isEmpty ? answer : "\(answer)\n\(back)",
                source: .manual,
                kind: .cloze,
                tags: tags,
                media: media,
                createdAt: now,
                dueAt: now
            )
        }
    }
}
