import Foundation
import CryptoKit

public struct CoreWordForm: Codable, Equatable, Sendable, Identifiable {
    public var display: String
    public var features: String
    public var morphology: FormMorphology? = nil
    public var id: String { display }
}

public struct CoreWordEditorialReview: Codable, Equatable, Sendable {
    public struct Reference: Codable, Equatable, Sendable {
        public var url: String
        public var scope: String
    }

    public var status: String
    public var date: String
    public var fields: [String]
    public var changedFields: [String]
    public var noteJa: String
    public var references: [Reference]
}

public struct CoreWordSelection: Codable, Equatable, Sendable {
    public var batch: String
    public var topic: String
    public var reasonJa: String
    public var selectionMethod: String
    public var frequencyStatus: String
    public var levelStatus: String
    public var reviewStatus: String
}

public struct CoreWord: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var language: Language
    public var level: CEFRLevel
    public var lemma: String
    public var partOfSpeech: String
    public var senseId: String
    public var meaningJa: String
    public var forms: [CoreWordForm]
    public var usageJa: String
    public var example: String
    public var exampleTranslationJa: String
    public var reading: String?
    public var exampleReading: String?
    public var editorialOrder: Int
    public var reviewStatus: String
    public var origin: String
    public var editorialReview: CoreWordEditorialReview? = nil
    public var lexicalFeatures: [String: String]? = nil
    public var selection: CoreWordSelection? = nil
}

public struct CorpusRank: Codable, Equatable, Sendable {
    public var form: String
    public var rank: Int
}

public struct VocabularyCatalog: Sendable {
    public var entries: [CoreWord]
    public var ranks: [String: CorpusRank]

    public init(entries: [CoreWord] = [], ranks: [String: CorpusRank] = [:]) {
        self.entries = entries
        self.ranks = ranks
    }

    private struct Evidence: Decodable {
        struct LanguageRanks: Decodable {
            var ranks: [String: CorpusRank]
        }
        var languages: [String: LanguageRanks]
    }

    public static func load(root: URL) throws -> VocabularyCatalog {
        let dir = root.appendingPathComponent("vocabulary")
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let entries = try decoder.decode([CoreWord].self, from: Data(contentsOf: dir.appendingPathComponent("core.json")))
        let evidence = try JSONDecoder().decode(Evidence.self, from: Data(contentsOf: dir.appendingPathComponent("subtitle-ranks.json")))
        guard Set(entries.map(\.id)).count == entries.count else { throw CocoaError(.fileReadCorruptFile) }
        var ranks: [String: CorpusRank] = [:]
        for entry in entries {
            ranks[entry.id] = evidence.languages[entry.language.rawValue]?.ranks[entry.lemma + "." + entry.senseId]
        }
        return VocabularyCatalog(entries: entries, ranks: ranks)
    }
}

public enum VocabularyMode: String, CaseIterable, Identifiable, Sendable {
    case recognition, production, listening, inflection
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .recognition: "意味"
        case .production: "記述"
        case .listening: "聞き取り"
        case .inflection: "語形"
        }
    }
}

public enum VocabularyStudyState: String, Sendable {
    case unseen, learning, due, retained
    public var title: String {
        switch self {
        case .unseen: "未登録"
        case .learning: "学習中"
        case .due: "要復習"
        case .retained: "定着目安"
        }
    }
}

public struct VocabularyService: Sendable {
    public init() {}

    // Keep case in German: e.g. nouns and pronouns can differ only by case.
    public static func spelling(_ text: String, language: Language) -> String {
        let value = text.precomposedStringWithCanonicalMapping
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        return language == .german ? value : value.lowercased()
    }

    private static func gloss(_ text: String) -> String {
        text.precomposedStringWithCanonicalMapping.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func glossMatches(_ a: String, _ b: String) -> Bool {
        // Do not equate different senses on spelling alone.
        let separators = CharacterSet(charactersIn: "、・／/;；")
        let x = Set(gloss(a).components(separatedBy: separators).map(gloss).filter { !$0.isEmpty })
        let y = Set(gloss(b).components(separatedBy: separators).map(gloss).filter { !$0.isEmpty })
        return !x.isEmpty && !y.isEmpty && (x.isSubset(of: y) || y.isSubset(of: x))
    }

    public func matches(term: String, meaning: String, language: Language, entries: [CoreWord]) -> CoreWord? {
        let termKey = Self.spelling(term, language: language)
        let hits = entries.filter { entry in
            guard entry.language == language, Self.glossMatches(meaning, entry.meaningJa) else { return false }
            return ([entry.lemma] + entry.forms.map(\.display)).contains { Self.spelling($0, language: language) == termKey }
        }
        return hits.count == 1 ? hits[0] : nil
    }

    private func stableID(_ value: String) -> UUID {
        var bytes = Array(SHA256.hash(data: Data(value.utf8)).prefix(16))
        bytes[6] = (bytes[6] & 0x0f) | 0x80
        bytes[8] = (bytes[8] & 0x3f) | 0x80
        return UUID(uuid: (bytes[0],bytes[1],bytes[2],bytes[3],bytes[4],bytes[5],bytes[6],bytes[7],
                           bytes[8],bytes[9],bytes[10],bytes[11],bytes[12],bytes[13],bytes[14],bytes[15]))
    }

    public func lessonWords(_ lesson: Lesson, catalog: VocabularyCatalog) -> [CoreWord] {
        var result: [CoreWord] = []
        var seen = Set<String>()
        func append(_ word: CoreWord) {
            if seen.insert(word.id).inserted { result.append(word) }
        }
        for item in lesson.targetVocab {
            if let core = matches(term: item.term, meaning: item.meaningJa, language: lesson.language, entries: catalog.entries) {
                append(core)
            } else {
                let id = "lesson." + stableID(lesson.language.rawValue + "|" + Self.spelling(item.term, language: lesson.language) + "|" + Self.gloss(item.meaningJa)).uuidString.lowercased()
                append(CoreWord(id: id, language: lesson.language, level: lesson.level, lemma: item.term, partOfSpeech: "",
                    senseId: "", meaningJa: item.meaningJa, forms: [], usageJa: "", example: item.example,
                    exampleTranslationJa: item.exampleTranslationJa, reading: item.reading, exampleReading: item.exampleReading,
                    editorialOrder: result.count + 1, reviewStatus: "lesson_draft", origin: "lesson"))
            }
        }
        for form in lesson.learningPlan?.introducedForms ?? [] {
            if let core = matches(term: form.display, meaning: form.meaningJa, language: lesson.language, entries: catalog.entries) {
                append(core)
            } else if !result.contains(where: { Self.spelling($0.lemma, language: lesson.language) == Self.spelling(form.display, language: lesson.language) && Self.glossMatches($0.meaningJa, form.meaningJa) }) {
                let id = "lesson." + stableID(lesson.language.rawValue + "|" + Self.spelling(form.display, language: lesson.language) + "|" + Self.gloss(form.meaningJa)).uuidString.lowercased()
                append(CoreWord(id: id, language: lesson.language, level: lesson.level, lemma: form.display, partOfSpeech: "",
                    senseId: "", meaningJa: form.meaningJa, forms: [], usageJa: "", example: "", exampleTranslationJa: "",
                    reading: form.reading, exampleReading: nil, editorialOrder: result.count + 1, reviewStatus: "lesson_draft", origin: "lesson"))
            }
        }
        return result
    }

    public func tag(_ word: CoreWord) -> String { "vocab:" + word.id }
    public func mode(of card: Card) -> VocabularyMode? {
        guard let value = card.tags.first(where: { $0.hasPrefix("vocab-mode:") }) else { return nil }
        return VocabularyMode(rawValue: String(value.dropFirst("vocab-mode:".count)))
    }

    public func makeCards(_ word: CoreWord, mode: VocabularyMode, deckID: UUID?, now: Date = Date()) -> [Card] {
        let detail = [word.meaningJa, word.reading ?? "", word.usageJa, word.example, word.exampleReading ?? "", word.exampleTranslationJa]
            .filter { !$0.isEmpty }.joined(separator: "\n")
        let tags = [tag(word), "vocab-mode:" + mode.rawValue, "vocabulary", word.level.rawValue]
        func card(front: String, back: String, suffix: String, kind: CardKind = .basic) -> Card {
            Card(id: stableID(word.id + "|" + mode.rawValue + "|" + suffix), deckID: deckID, language: word.language,
                 front: front, back: back, source: .manual, kind: kind, tags: tags, createdAt: now, dueAt: now, updatedAt: now)
        }
        switch mode {
        case .recognition: return [card(front: word.lemma, back: detail, suffix: "main")]
        case .production: return [card(front: word.meaningJa + "\n（" + word.language.displayNameJa + "で記述）", back: word.lemma, suffix: "main", kind: .reverse)]
        case .listening: return [card(front: word.lemma, back: detail, suffix: "main")]
        case .inflection:
            return word.forms.map { form in
                card(front: word.lemma + "\n" + form.features, back: form.display, suffix: form.display)
            }
        }
    }

    // Existing personal cards can be linked only when spelling AND meaning are unambiguous.
    // Listening/inflection cards deliberately never use this heuristic.
    public func legacyRecognition(_ card: Card, entries: [CoreWord]) -> CoreWord? {
        guard card.deletedAt == nil, mode(of: card) == nil, card.kind == .basic else { return nil }
        guard let meaning = card.back.split(whereSeparator: \.isNewline).first else { return nil }
        // An inflected surface card cannot substitute for a lemma recall card.
        guard let word = matches(term: card.front, meaning: String(meaning), language: card.language, entries: entries),
              Self.spelling(card.front, language: card.language) == Self.spelling(word.lemma, language: word.language) else { return nil }
        return word
    }

    public func cards(for word: CoreWord, in cards: [Card], mode: VocabularyMode = .recognition) -> [Card] {
        cards.filter { card in
            guard card.deletedAt == nil, card.language == word.language else { return false }
            return card.tags.contains(tag(word)) && self.mode(of: card) == mode
        }
    }

    public func status(_ cards: [Card], logs: [ReviewLog], now: Date = Date()) -> VocabularyStudyState {
        guard !cards.isEmpty else { return .unseen }
        if cards.contains(where: { $0.state != .new && $0.dueAt <= now }) { return .due }
        // Explicitly a heuristic, not a memory probability or CEFR claim.
        let retained = cards.allSatisfy { card in
            guard card.intervalDays >= 21, card.dueAt > now,
                  let last = logs.filter({ $0.cardID == card.id && $0.reviewedAt <= now }).max(by: { $0.reviewedAt < $1.reviewedAt }) else { return false }
            return last.rating == .good || last.rating == .easy
        }
        return retained ? .retained : .learning
    }

    public func newWordCapacity(cards: [Card], logs: [ReviewLog], options: StudyOptions, now: Date = Date(), calendar: Calendar = .current) -> Int {
        let first = Dictionary(grouping: logs.filter { $0.reviewedAt <= now }, by: \.cardID).compactMapValues { $0.map(\.reviewedAt).min() }
        let today = calendar.startOfDay(for: now)
        let consumed = first.values.filter { $0 >= today }.count
        let pending = cards.filter { $0.deletedAt == nil && $0.state == .new }.count
        let overdue = cards.filter { $0.deletedAt == nil && $0.state != .new && $0.dueAt <= now }.count
        let reviewed = logs.filter { $0.reviewedAt >= today && $0.reviewedAt <= now }.count
        let remainingNew = max(0, min(options.dailyNewLimit, 10) - consumed - pending)
        let remainingReview = max(0, options.dailyReviewLimit - reviewed - overdue - pending)
        let limit = min(remainingNew, remainingReview)
        return limit
    }

    /// Recheck the current budget and existing recognition cards before committing a preview.
    public func previewCandidates(_ words: [CoreWord], language: Language, cards: [Card], logs: [ReviewLog], options: StudyOptions, now: Date = Date(), calendar: Calendar = .current) -> [CoreWord] {
        let limit = newWordCapacity(cards: cards, logs: logs, options: options, now: now, calendar: calendar)
        var seen = Set<String>()
        return Array(words.filter {
            $0.language == language && seen.insert($0.id).inserted && self.cards(for: $0, in: cards).isEmpty
        }.prefix(limit))
    }

    public func suggestedWords(language: Language, level: CEFRLevel, catalog: VocabularyCatalog, lesson: Lesson?, cards: [Card], logs: [ReviewLog], options: StudyOptions, now: Date = Date(), calendar: Calendar = .current) -> [CoreWord] {
        let standard = catalog.entries.filter { $0.language == language && $0.level.sortIndex <= level.sortIndex }
            .sorted { a,b in
                if a.level != b.level { return a.level.sortIndex < b.level.sortIndex }
                let ar = catalog.ranks[a.id]?.rank ?? Int.max, br = catalog.ranks[b.id]?.rank ?? Int.max
                if ar != br { return ar < br }
                return a.editorialOrder < b.editorialOrder
            }
        let prep = (lesson.map { lessonWords($0, catalog: catalog) } ?? []).filter { $0.level.sortIndex <= level.sortIndex }
        return previewCandidates(prep + standard, language: language, cards: cards, logs: logs, options: options, now: now, calendar: calendar)
    }
}
