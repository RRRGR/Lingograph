import XCTest
@testable import Lingograph

final class RemoteSyncTests: XCTestCase {
    @MainActor
    func testSyncSettingsPersistAcrossAppStoreRecreation() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let fileURL = directory.appendingPathComponent("user-data.json")
        let userDataStore = JSONUserDataStore(fileURL: fileURL)
        let apiKeyStore = InMemoryAPIKeyStore()
        let firstStore = AppStore(apiKeyStore: apiKeyStore, userDataStore: userDataStore)

        firstStore.syncMetadata.isEnabled = true
        firstStore.syncServerURLText = " https://lingograph.example.ts.net/ "
        firstStore.syncAuthTokenText = " test-sync-token "
        let didSave = firstStore.saveSyncSettings()

        let persisted = try userDataStore.load()
        let recreatedStore = AppStore(
            syncMetadata: persisted.syncMetadata,
            apiKeyStore: apiKeyStore,
            userDataStore: userDataStore
        )

        XCTAssertTrue(didSave)
        XCTAssertEqual(firstStore.syncStatusMessage, "同期設定を保存しました")
        XCTAssertTrue(recreatedStore.syncMetadata.isEnabled)
        XCTAssertEqual(recreatedStore.syncServerURLText, "https://lingograph.example.ts.net/")
        XCTAssertEqual(recreatedStore.syncAuthTokenText, "test-sync-token")
    }

    @MainActor
    func testSyncSettingsReportPersistenceFailure() {
        let store = AppStore(
            apiKeyStore: InMemoryAPIKeyStore(),
            userDataStore: FailingUserDataStore()
        )
        store.syncServerURLText = "https://lingograph.example.ts.net"
        store.syncAuthTokenText = "test-sync-token"

        let didSave = store.saveSyncSettings()

        XCTAssertFalse(didSave)
        XCTAssertTrue(store.syncStatusMessage?.contains("同期設定の保存に失敗しました") == true)
    }

    func testPersistedUserDataRoundTripsIdentifierFields() throws {
        let timestamp = Date(timeIntervalSince1970: 1_700_000_000)
        let deck = Deck(
            name: "German",
            parentID: UUID(),
            createdAt: timestamp,
            updatedAt: timestamp
        )
        let card = Card(
            noteID: UUID(),
            deckID: deck.id,
            language: .german,
            front: "Hallo",
            back: "こんにちは",
            source: .lesson(lessonID: "lesson-1", exerciseID: "exercise-1"),
            createdAt: timestamp,
            dueAt: timestamp,
            updatedAt: timestamp
        )
        let gradingResult = GradingResult(
            recognizedText: "Hallo",
            isCorrect: true,
            score: 1,
            correctedAnswer: "Hallo",
            feedbackJa: "正解",
            mistakes: [],
            cardsToCreate: []
        )
        let attempt = Attempt(
            lessonID: "lesson-1",
            exerciseID: "exercise-1",
            inputMode: .keyboard,
            submittedAnswer: "Hallo",
            gradingResult: gradingResult,
            createdAt: timestamp,
            updatedAt: timestamp
        )
        let reviewLog = ReviewLog(
            cardID: card.id,
            rating: .good,
            reviewedAt: timestamp,
            previousIntervalDays: 0,
            newIntervalDays: 1,
            nextReviewAt: timestamp
        )
        let progress = LessonProgress(
            lessonID: "lesson-1",
            completedExerciseIDs: ["exercise-1"],
            isCompleted: true,
            updatedAt: timestamp
        )
        let tombstone = SyncTombstone(
            entityKind: .card,
            entityID: UUID().uuidString,
            deletedAt: timestamp
        )
        let data = PersistedUserData(
            decks: [deck],
            cards: [card],
            reviewLogs: [reviewLog],
            attempts: [attempt],
            progressByLessonID: ["lesson-1": progress],
            studyOptions: StudyOptions(updatedAt: timestamp),
            syncMetadata: SyncMetadata(
                isEnabled: true,
                deviceID: UUID(),
                serverBaseURLString: "https://lingograph.example.ts.net",
                lastSyncedAt: timestamp
            ),
            syncTombstones: [tombstone]
        )
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = JSONUserDataStore(fileURL: directory.appendingPathComponent("user-data.json"))

        try store.save(data)
        let loaded = try store.load()

        XCTAssertEqual(loaded, data)
    }

    func testSyncMergesAppendOnlyReviewLogsAndLatestCards() async throws {
        let cardID = UUID()
        let older = Date(timeIntervalSince1970: 100)
        let newer = Date(timeIntervalSince1970: 200)
        let localCard = Card(
            id: cardID,
            language: .german,
            front: "Hallo",
            back: "こんにちは",
            source: .manual,
            updatedAt: older
        )
        let remoteCard = Card(
            id: cardID,
            language: .german,
            front: "Hallo!",
            back: "こんにちは",
            source: .manual,
            updatedAt: newer
        )
        let localLog = ReviewLog(
            cardID: cardID,
            rating: .good,
            reviewedAt: older,
            previousIntervalDays: 0,
            newIntervalDays: 1,
            nextReviewAt: newer
        )
        let remoteLog = ReviewLog(
            cardID: cardID,
            rating: .easy,
            reviewedAt: newer,
            previousIntervalDays: 1,
            newIntervalDays: 4,
            nextReviewAt: newer
        )
        let client = InMemoryRemoteSyncClient(snapshot: RemoteSyncSnapshot(cards: [remoteCard], reviewLogs: [remoteLog]))
        let service = RemoteSyncService(client: client)
        let result = try await service.synchronize(PersistedUserData(cards: [localCard], reviewLogs: [localLog]))

        XCTAssertEqual(result.cards.first?.front, "Hallo!")
        XCTAssertEqual(result.reviewLogs.count, 2)
        XCTAssertEqual(client.savedSnapshot?.cards.first?.front, "Hallo!")
    }

    func testSyncTombstoneRemovesRemoteCard() async throws {
        let cardID = UUID()
        let card = Card(
            id: cardID,
            language: .swedish,
            front: "Hej",
            back: "こんにちは",
            source: .manual,
            updatedAt: Date(timeIntervalSince1970: 100)
        )
        let tombstone = SyncTombstone(
            entityKind: .card,
            entityID: cardID.uuidString,
            deletedAt: Date(timeIntervalSince1970: 200)
        )
        let client = InMemoryRemoteSyncClient(snapshot: RemoteSyncSnapshot(cards: [card]))
        let service = RemoteSyncService(client: client)
        let result = try await service.synchronize(PersistedUserData(syncTombstones: [tombstone]))

        XCTAssertTrue(result.cards.isEmpty)
        XCTAssertEqual(result.syncTombstones, [tombstone])
    }

    func testWordKnowledgeMergePreservesNewerUnmark() {
        let old = WordKnowledgeDecision(isKnown: true, updatedAt: Date(timeIntervalSince1970: 1))
        let new = WordKnowledgeDecision(isKnown: false, updatedAt: Date(timeIntervalSince1970: 2))
        let result = WordKnowledgeService.merge(["finnish": ["kirja": old]], ["finnish": ["kirja": new]])
        XCTAssertEqual(result["finnish"]?["kirja"], new)
        XCTAssertEqual(WordKnowledgeService.merge(["finnish": ["kirja": new]], ["finnish": ["kirja": old]]), result)
    }

    func testSyncMergesLessonProgressByUnion() async throws {
        let local = LessonProgress(
            lessonID: "lesson-1",
            completedExerciseIDs: ["a"],
            isCompleted: false,
            updatedAt: Date(timeIntervalSince1970: 100)
        )
        let remote = LessonProgress(
            lessonID: "lesson-1",
            completedExerciseIDs: ["b"],
            isCompleted: true,
            updatedAt: Date(timeIntervalSince1970: 200)
        )
        let client = InMemoryRemoteSyncClient(snapshot: RemoteSyncSnapshot(progressByLessonID: ["lesson-1": remote]))
        let service = RemoteSyncService(client: client)
        let result = try await service.synchronize(PersistedUserData(progressByLessonID: ["lesson-1": local]))

        XCTAssertEqual(result.progressByLessonID["lesson-1"]?.completedExerciseIDs, ["a", "b"])
        XCTAssertEqual(result.progressByLessonID["lesson-1"]?.isCompleted, false)
    }
}

private final class InMemoryAPIKeyStore: APIKeyStore, @unchecked Sendable {
    private var syncToken = ""

    func loadGeminiAPIKey() -> String { "" }
    func loadGeminiAPIKeys() -> [String] { [] }
    func loadSyncAuthToken() -> String { syncToken }
    func saveGeminiAPIKey(_ key: String) throws {}
    func saveGeminiAPIKeys(_ keys: [String]) throws {}
    func saveSyncAuthToken(_ token: String) throws { syncToken = token }
}

private struct FailingUserDataStore: UserDataStore {
    struct SaveError: Error {}

    func load() throws -> PersistedUserData { PersistedUserData() }
    func save(_ data: PersistedUserData) throws { throw SaveError() }
}

private final class InMemoryRemoteSyncClient: RemoteSyncClient, @unchecked Sendable {
    var snapshot: RemoteSyncSnapshot
    var savedSnapshot: RemoteSyncSnapshot?

    init(snapshot: RemoteSyncSnapshot) {
        self.snapshot = snapshot
    }

    func fetchSnapshot() async throws -> RemoteSyncSnapshot {
        snapshot
    }

    func saveSnapshot(_ snapshot: RemoteSyncSnapshot) async throws {
        savedSnapshot = snapshot
        self.snapshot = snapshot
    }
}
