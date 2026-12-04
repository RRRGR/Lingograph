import Foundation

public struct RemoteSyncSnapshot: Codable, Sendable {
    public var decks: [Deck]
    public var cards: [Card]
    public var reviewLogs: [ReviewLog]
    public var attempts: [Attempt]
    public var progressByLessonID: [String: LessonProgress]
    public var studyOptions: StudyOptions
    public var tombstones: [SyncTombstone]
    public var wordKnowledge: WordKnowledge

    public init(
        decks: [Deck] = [],
        cards: [Card] = [],
        reviewLogs: [ReviewLog] = [],
        attempts: [Attempt] = [],
        progressByLessonID: [String: LessonProgress] = [:],
        studyOptions: StudyOptions = StudyOptions(),
        tombstones: [SyncTombstone] = [],
        wordKnowledge: WordKnowledge = [:]
    ) {
        self.decks = decks
        self.cards = cards
        self.reviewLogs = reviewLogs
        self.attempts = attempts
        self.progressByLessonID = progressByLessonID
        self.studyOptions = studyOptions
        self.tombstones = tombstones
        self.wordKnowledge = wordKnowledge
    }

    private enum CodingKeys: String, CodingKey {
        case decks
        case cards
        case reviewLogs
        case attempts
        case progressByLessonID = "progressByLessonId"
        case studyOptions
        case tombstones
        case wordKnowledge
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        decks = try c.decodeIfPresent([Deck].self, forKey: .decks) ?? []
        cards = try c.decodeIfPresent([Card].self, forKey: .cards) ?? []
        reviewLogs = try c.decodeIfPresent([ReviewLog].self, forKey: .reviewLogs) ?? []
        attempts = try c.decodeIfPresent([Attempt].self, forKey: .attempts) ?? []
        progressByLessonID = try c.decodeIfPresent([String: LessonProgress].self, forKey: .progressByLessonID) ?? [:]
        studyOptions = try c.decodeIfPresent(StudyOptions.self, forKey: .studyOptions) ?? StudyOptions(updatedAt: Date(timeIntervalSince1970: 0))
        tombstones = try c.decodeIfPresent([SyncTombstone].self, forKey: .tombstones) ?? []
        wordKnowledge = try c.decodeIfPresent(WordKnowledge.self, forKey: .wordKnowledge) ?? [:]
    }
}

public protocol RemoteSyncClient: Sendable {
    func fetchSnapshot() async throws -> RemoteSyncSnapshot
    func saveSnapshot(_ snapshot: RemoteSyncSnapshot) async throws
}

public enum RemoteSyncError: LocalizedError, Equatable {
    case missingServerURL
    case invalidServerURL(String)
    case missingAuthToken
    case badHTTPStatus(Int)

    public var errorDescription: String? {
        switch self {
        case .missingServerURL:
            "同期サーバーURLを設定してください。"
        case .invalidServerURL(let value):
            "同期サーバーURLが不正です: \(value)"
        case .missingAuthToken:
            "同期トークンを設定してください。"
        case .badHTTPStatus(let status):
            "同期サーバーがエラーを返しました: HTTP \(status)"
        }
    }
}

public struct RemoteSyncService: Sendable {
    private let client: (any RemoteSyncClient)?

    public init(client: (any RemoteSyncClient)? = nil) {
        self.client = client
    }

    public func synchronize(
        _ localData: PersistedUserData,
        serverBaseURLString: String = "",
        authToken: String = ""
    ) async throws -> PersistedUserData {
        let client = try client ?? HTTPRemoteSyncClient(
            baseURL: makeBaseURL(serverBaseURLString),
            authToken: makeAuthToken(authToken)
        )
        let remote = try await client.fetchSnapshot()
        let merged = merge(local: snapshot(from: localData), remote: remote)
        try await client.saveSnapshot(merged)
        var metadata = localData.syncMetadata
        metadata.lastSyncedAt = Date()
        metadata.lastErrorMessage = nil
        return PersistedUserData(
            decks: merged.decks,
            cards: merged.cards,
            reviewLogs: merged.reviewLogs,
            attempts: merged.attempts,
            progressByLessonID: merged.progressByLessonID,
            studyOptions: merged.studyOptions,
            syncMetadata: metadata,
            syncTombstones: merged.tombstones,
            wordKnowledge: merged.wordKnowledge
        )
    }

    private func makeBaseURL(_ value: String) throws -> URL {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw RemoteSyncError.missingServerURL }
        guard let url = URL(string: trimmed), url.scheme != nil, url.host != nil else {
            throw RemoteSyncError.invalidServerURL(value)
        }
        return url
    }

    private func makeAuthToken(_ value: String) throws -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw RemoteSyncError.missingAuthToken }
        return trimmed
    }

    private func snapshot(from data: PersistedUserData) -> RemoteSyncSnapshot {
        RemoteSyncSnapshot(
            decks: data.decks,
            cards: data.cards,
            reviewLogs: data.reviewLogs,
            attempts: data.attempts,
            progressByLessonID: data.progressByLessonID,
            studyOptions: data.studyOptions,
            tombstones: data.syncTombstones,
            wordKnowledge: data.wordKnowledge
        )
    }

    public func merge(local: RemoteSyncSnapshot, remote: RemoteSyncSnapshot) -> RemoteSyncSnapshot {
        let tombstones = latestTombstones(local.tombstones + remote.tombstones)
        return RemoteSyncSnapshot(
            decks: mergeMutable(local.decks, remote.decks, tombstones: tombstones, kind: .deck, id: \.id, updatedAt: \.updatedAt),
            cards: mergeMutable(local.cards, remote.cards, tombstones: tombstones, kind: .card, id: \.id, updatedAt: \.updatedAt),
            reviewLogs: mergeAppendOnly(local.reviewLogs, remote.reviewLogs, tombstones: tombstones, kind: .reviewLog, id: \.id),
            attempts: mergeMutable(local.attempts, remote.attempts, tombstones: tombstones, kind: .attempt, id: \.id, updatedAt: \.updatedAt),
            progressByLessonID: mergeProgress(local.progressByLessonID, remote.progressByLessonID, tombstones: tombstones),
            studyOptions: local.studyOptions.updatedAt >= remote.studyOptions.updatedAt ? local.studyOptions : remote.studyOptions,
            tombstones: tombstones,
            wordKnowledge: WordKnowledgeService.merge(local.wordKnowledge, remote.wordKnowledge)
        )
    }

    private func latestTombstones(_ tombstones: [SyncTombstone]) -> [SyncTombstone] {
        Dictionary(grouping: tombstones, by: \.id)
            .compactMap { $0.value.max { $0.deletedAt < $1.deletedAt } }
            .sorted { $0.id < $1.id }
    }

    private func mergeMutable<T, ID>(
        _ local: [T],
        _ remote: [T],
        tombstones: [SyncTombstone],
        kind: SyncEntityKind,
        id: KeyPath<T, ID>,
        updatedAt: KeyPath<T, Date>
    ) -> [T] where ID: CustomStringConvertible, ID: Hashable {
        let deletedAtByID = Dictionary(uniqueKeysWithValues: tombstones
            .filter { $0.entityKind == kind }
            .map { ($0.entityID, $0.deletedAt) })
        let grouped = Dictionary(grouping: local + remote) { item in
            item[keyPath: id].description
        }
        return grouped.compactMap { entityID, values in
            let newest = values.max { $0[keyPath: updatedAt] < $1[keyPath: updatedAt] }
            guard let newest else { return nil }
            if let deletedAt = deletedAtByID[entityID], deletedAt >= newest[keyPath: updatedAt] {
                return nil
            }
            return newest
        }
        .sorted { $0[keyPath: id].description < $1[keyPath: id].description }
    }

    private func mergeAppendOnly<T, ID>(
        _ local: [T],
        _ remote: [T],
        tombstones: [SyncTombstone],
        kind: SyncEntityKind,
        id: KeyPath<T, ID>
    ) -> [T] where ID: CustomStringConvertible, ID: Hashable {
        let deletedIDs = Set(tombstones.filter { $0.entityKind == kind }.map(\.entityID))
        var byID: [String: T] = [:]
        for item in local + remote {
            let entityID = item[keyPath: id].description
            guard !deletedIDs.contains(entityID) else { continue }
            byID[entityID] = item
        }
        return byID.keys.sorted().compactMap { byID[$0] }
    }

    private func mergeProgress(
        _ local: [String: LessonProgress],
        _ remote: [String: LessonProgress],
        tombstones: [SyncTombstone]
    ) -> [String: LessonProgress] {
        let deletedIDs = Set(tombstones.filter { $0.entityKind == .lessonProgress }.map(\.entityID))
        var merged = remote
        for (lessonID, localProgress) in local {
            guard !deletedIDs.contains(lessonID) else {
                merged.removeValue(forKey: lessonID)
                continue
            }
            guard let remoteProgress = merged[lessonID] else {
                merged[lessonID] = localProgress
                continue
            }
            merged[lessonID] = LessonProgress(
                lessonID: lessonID,
                completedExerciseIDs: localProgress.completedExerciseIDs.union(remoteProgress.completedExerciseIDs),
                isCompleted: false, // Recomputed from merged attempts against the current curriculum by AppStore.
                correctExerciseIDs: [],
                updatedAt: max(localProgress.updatedAt, remoteProgress.updatedAt)
            )
        }
        for deletedID in deletedIDs {
            merged.removeValue(forKey: deletedID)
        }
        return merged
    }
}

public final class HTTPRemoteSyncClient: RemoteSyncClient, @unchecked Sendable {
    private let baseURL: URL
    private let authToken: String
    private let session: URLSession
    private let encoder = JSONEncoder.lingographContentEncoder
    private let decoder = JSONDecoder.lingographContentDecoder

    public init(baseURL: URL, authToken: String, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.authToken = authToken
        self.session = session
    }

    public func fetchSnapshot() async throws -> RemoteSyncSnapshot {
        var request = URLRequest(url: endpointURL)
        request.httpMethod = "GET"
        authorize(&request)
        let (data, response) = try await session.data(for: request)
        try validate(response)
        return try decoder.decode(RemoteSyncSnapshot.self, from: data)
    }

    public func saveSnapshot(_ snapshot: RemoteSyncSnapshot) async throws {
        var request = URLRequest(url: endpointURL)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        authorize(&request)
        request.httpBody = try encoder.encode(snapshot)
        let (_, response) = try await session.data(for: request)
        try validate(response)
    }

    private var endpointURL: URL {
        baseURL.appendingPathComponent("api").appendingPathComponent("sync").appendingPathComponent("snapshot")
    }

    private func authorize(_ request: inout URLRequest) {
        request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
    }

    private func validate(_ response: URLResponse) throws {
        guard let httpResponse = response as? HTTPURLResponse else { return }
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw RemoteSyncError.badHTTPStatus(httpResponse.statusCode)
        }
    }
}
