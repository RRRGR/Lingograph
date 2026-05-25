import Foundation

public struct PersistedUserData: Codable, Equatable, Sendable {
    public var cards: [Card]
    public var reviewLogs: [ReviewLog]
    public var attempts: [Attempt]
    public var progressByLessonID: [String: LessonProgress]

    public init(
        cards: [Card] = [],
        reviewLogs: [ReviewLog] = [],
        attempts: [Attempt] = [],
        progressByLessonID: [String: LessonProgress] = [:]
    ) {
        self.cards = cards
        self.reviewLogs = reviewLogs
        self.attempts = attempts
        self.progressByLessonID = progressByLessonID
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
