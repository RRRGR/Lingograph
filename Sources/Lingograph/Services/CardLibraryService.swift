import Foundation

public struct CardLibraryService: Sendable {
    public init() {}

    public func filter(_ cards: [Card], query: CardSearchQuery) -> [Card] {
        let needle = query.text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = cards.filter { card in
            let matchesText = needle.isEmpty
                || card.front.lowercased().contains(needle)
                || card.back.lowercased().contains(needle)
                || card.tags.contains { $0.lowercased().contains(needle) }
            let matchesDeck = query.deckID == nil || card.deckID == query.deckID
            let matchesTag = query.tag == nil || card.tags.contains(query.tag ?? "")
            let matchesLanguage = query.language == nil || card.language == query.language
            let matchesState = query.state == nil || card.state == query.state
            return matchesText && matchesDeck && matchesTag && matchesLanguage && matchesState
        }

        return sort(filtered, order: query.sortOrder)
    }

    public func sort(_ cards: [Card], order: CardSortOrder) -> [Card] {
        cards.sorted { lhs, rhs in
            switch order {
            case .dueSoonest:
                if lhs.dueAt == rhs.dueAt { return lhs.createdAt < rhs.createdAt }
                return lhs.dueAt < rhs.dueAt
            case .newest:
                return lhs.createdAt > rhs.createdAt
            case .front:
                return lhs.front.localizedCaseInsensitiveCompare(rhs.front) == .orderedAscending
            case .interval:
                if lhs.intervalDays == rhs.intervalDays { return lhs.dueAt < rhs.dueAt }
                return lhs.intervalDays > rhs.intervalDays
            }
        }
    }

    public func allTags(in cards: [Card]) -> [String] {
        Array(Set(cards.flatMap(\.tags))).sorted()
    }

    public func stats(cards: [Card], logs: [ReviewLog], at date: Date = Date()) -> ReviewStats {
        let correctReviews = logs.filter { $0.rating == .hard || $0.rating == .good || $0.rating == .easy }.count
        return ReviewStats(
            totalCards: cards.count,
            newCards: cards.filter { $0.state == .new }.count,
            learningCards: cards.filter { $0.state == .learning || $0.state == .relearning }.count,
            reviewCards: cards.filter { $0.state == .review }.count,
            dueCards: cards.filter { $0.dueAt <= date }.count,
            totalReviews: logs.count,
            correctReviews: correctReviews
        )
    }

    public func exportCardsJSON(_ cards: [Card]) throws -> String {
        let encoder = JSONEncoder.lingographContentEncoder
        encoder.outputFormatting.insert(.prettyPrinted)
        return String(data: try encoder.encode(cards), encoding: .utf8) ?? "[]"
    }

    public func importCardsJSON(_ text: String) throws -> [Card] {
        try JSONDecoder.lingographContentDecoder.decode([Card].self, from: Data(text.utf8))
    }

    public func exportCardsCSV(_ cards: [Card], decks: [Deck]) -> String {
        let deckNames = Dictionary(uniqueKeysWithValues: decks.map { ($0.id, $0.name) })
        let header = "front,back,language,deck,tags,kind"
        let rows = cards.map { card in
            [
                csvEscape(card.front),
                csvEscape(card.back),
                csvEscape(card.language.rawValue),
                csvEscape(card.deckID.flatMap { deckNames[$0] } ?? ""),
                csvEscape(card.tags.joined(separator: " ")),
                csvEscape(card.kind.rawValue)
            ].joined(separator: ",")
        }
        return ([header] + rows).joined(separator: "\n")
    }

    public func importCardsCSV(
        _ text: String,
        defaultDeckID: UUID?,
        defaultLanguage: Language = .english
    ) -> [Card] {
        text
            .components(separatedBy: .newlines)
            .dropFirst()
            .compactMap { line -> Card? in
                let columns = parseCSVLine(line)
                guard columns.count >= 2,
                      !columns[0].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    return nil
                }
                let language = columns.indices.contains(2) ? Language(rawValue: columns[2]) ?? defaultLanguage : defaultLanguage
                let tags = columns.indices.contains(4) ? CardFactory().normalizedTags([columns[4]]) : []
                let kind = columns.indices.contains(5) ? CardKind(rawValue: columns[5]) ?? .basic : .basic
                return Card(
                    deckID: defaultDeckID,
                    language: language,
                    front: columns[0],
                    back: columns[1],
                    source: .manual,
                    kind: kind,
                    tags: tags
                )
            }
    }

    private func csvEscape(_ value: String) -> String {
        let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
        return "\"\(escaped)\""
    }

    private func parseCSVLine(_ line: String) -> [String] {
        var columns: [String] = []
        var current = ""
        var isQuoted = false
        var iterator = line.makeIterator()
        while let character = iterator.next() {
            if character == "\"" {
                if isQuoted {
                    if let next = iterator.next() {
                        if next == "\"" {
                            current.append("\"")
                        } else if next == "," {
                            columns.append(current)
                            current = ""
                            isQuoted = false
                        } else {
                            isQuoted = false
                            current.append(next)
                        }
                    } else {
                        isQuoted = false
                    }
                } else {
                    isQuoted = true
                }
            } else if character == "," && !isQuoted {
                columns.append(current)
                current = ""
            } else {
                current.append(character)
            }
        }
        columns.append(current)
        return columns
    }
}
