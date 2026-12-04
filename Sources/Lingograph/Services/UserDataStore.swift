import Foundation

/// An explicit per-form decision. Unknown is retained to propagate unmarking to another device.
public struct WordKnowledgeDecision: Codable, Equatable, Sendable {
    public var isKnown: Bool
    public var updatedAt: Date
    public init(isKnown: Bool, updatedAt: Date = Date()) {
        self.isKnown = isKnown
        self.updatedAt = updatedAt
    }
}

public typealias WordKnowledge = [String: [String: WordKnowledgeDecision]]

public enum WordKnowledgeService {
    public static func merge(_ lhs: WordKnowledge, _ rhs: WordKnowledge) -> WordKnowledge {
        var result = lhs
        for (language, words) in rhs {
            for (key, decision) in words {
                if let prior = result[language]?[key] {
                    // Equal timestamps deterministically favor the more cautious unknown decision.
                    if prior.updatedAt > decision.updatedAt ||
                        (prior.updatedAt == decision.updatedAt && !prior.isKnown) { continue }
                }
                result[language, default: [:]][key] = decision
            }
        }
        return result
    }
}

public struct PersistedUserData: Codable, Equatable, Sendable {
    public var decks: [Deck]
    public var cards: [Card]
    public var reviewLogs: [ReviewLog]
    public var attempts: [Attempt]
    public var progressByLessonID: [String: LessonProgress]
    public var studyOptions: StudyOptions
    public var syncMetadata: SyncMetadata
    public var syncTombstones: [SyncTombstone]
    public var wordKnowledge: WordKnowledge

    public init(
        decks: [Deck] = [],
        cards: [Card] = [],
        reviewLogs: [ReviewLog] = [],
        attempts: [Attempt] = [],
        progressByLessonID: [String: LessonProgress] = [:],
        studyOptions: StudyOptions = StudyOptions(),
        syncMetadata: SyncMetadata = SyncMetadata(),
        syncTombstones: [SyncTombstone] = [],
        wordKnowledge: WordKnowledge = [:]
    ) {
        self.decks = decks
        self.cards = cards
        self.reviewLogs = reviewLogs
        self.attempts = attempts
        self.progressByLessonID = progressByLessonID
        self.studyOptions = studyOptions
        self.syncMetadata = syncMetadata
        self.syncTombstones = syncTombstones
        self.wordKnowledge = wordKnowledge
    }

    private enum CodingKeys: String, CodingKey {
        case decks
        case cards
        case reviewLogs
        case attempts
        case progressByLessonID = "progressByLessonId"
        case studyOptions
        case syncMetadata
        case syncTombstones
        case wordKnowledge
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.decks = try container.decodeIfPresent([Deck].self, forKey: .decks) ?? []
        self.cards = try container.decodeIfPresent([Card].self, forKey: .cards) ?? []
        self.reviewLogs = try container.decodeIfPresent([ReviewLog].self, forKey: .reviewLogs) ?? []
        self.attempts = try container.decodeIfPresent([Attempt].self, forKey: .attempts) ?? []
        self.progressByLessonID = try container.decodeIfPresent([String: LessonProgress].self, forKey: .progressByLessonID) ?? [:]
        self.studyOptions = try container.decodeIfPresent(StudyOptions.self, forKey: .studyOptions) ?? StudyOptions()
        self.syncMetadata = try container.decodeIfPresent(SyncMetadata.self, forKey: .syncMetadata) ?? SyncMetadata()
        self.wordKnowledge = try container.decodeIfPresent(WordKnowledge.self, forKey: .wordKnowledge) ?? [:]
        self.syncTombstones = try container.decodeIfPresent([SyncTombstone].self, forKey: .syncTombstones) ?? []
    }
}

public protocol UserDataStore: Sendable {
    func load() throws -> PersistedUserData
    func save(_ data: PersistedUserData) throws
}

public struct JSONUserDataStore: UserDataStore {
    private let fileURL: URL
    private let encoder = JSONEncoder.lingographContentEncoder
    private let decoder = JSONDecoder.lingographContentDecoder

    public init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
                .appendingPathComponent("Lingograph", isDirectory: true)
            self.fileURL = directory.appendingPathComponent("user-data.json")
        }
    }

    public func load() throws -> PersistedUserData {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return PersistedUserData()
        }
        let data = try Data(contentsOf: fileURL)
        return try decoder.decode(PersistedUserData.self, from: data)
    }

    public func save(_ data: PersistedUserData) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try encoder.encode(data).write(to: fileURL, options: [.atomic])
    }
}
