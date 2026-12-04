import Foundation

public struct LessonProgress: Codable, Equatable, Sendable {
    public var lessonID: String
    public var completedExerciseIDs: Set<String>
    public var correctExerciseIDs: Set<String>
    public var isCompleted: Bool
    public var updatedAt: Date

    public init(
        lessonID: String,
        completedExerciseIDs: Set<String> = [],
        isCompleted: Bool = false,
        correctExerciseIDs: Set<String> = [],
        updatedAt: Date = Date()
    ) {
        self.lessonID = lessonID
        self.completedExerciseIDs = completedExerciseIDs
        self.isCompleted = isCompleted
        self.correctExerciseIDs = correctExerciseIDs
        self.updatedAt = updatedAt
    }

    private enum CodingKeys: String, CodingKey {
        case lessonID = "lessonId"
        case completedExerciseIDs = "completedExerciseIds"
        case correctExerciseIDs = "correctExerciseIds"
        case isCompleted
        case updatedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.lessonID = try container.decode(String.self, forKey: .lessonID)
        self.completedExerciseIDs = try container.decodeIfPresent(Set<String>.self, forKey: .completedExerciseIDs) ?? []
        self.correctExerciseIDs = try container.decodeIfPresent(Set<String>.self, forKey: .correctExerciseIDs) ?? []
        self.isCompleted = try container.decodeIfPresent(Bool.self, forKey: .isCompleted) ?? false
        self.updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
    }
}

public struct LessonProgressService: Sendable {
    public init() {}

    public func recordAttempt(_ attempt: Attempt, lesson: Lesson, progress: LessonProgress?) -> LessonProgress {
        var updated = progress ?? LessonProgress(lessonID: lesson.id)
        let exerciseIDs = Set(lesson.exercises.map(\.id))
        guard attempt.lessonID == lesson.id, exerciseIDs.contains(attempt.exerciseID) else { return updated }
        updated.completedExerciseIDs.insert(attempt.exerciseID)
        if attempt.gradingResult.isCorrect {
            updated.correctExerciseIDs.insert(attempt.exerciseID)
        } else {
            updated.correctExerciseIDs.remove(attempt.exerciseID)
        }
        updated.isCompleted = !exerciseIDs.isEmpty && exerciseIDs.isSubset(of: updated.correctExerciseIDs)
        updated.updatedAt = attempt.createdAt
        return updated
    }

    /// Derive current mastery evidence from the latest non-deleted attempts, not from legacy completion flags.
    public func rebuild(courses: [Course], attempts: [Attempt], existing: [String: LessonProgress]) -> [String: LessonProgress] {
        var result = existing
        let grouped = Dictionary(grouping: attempts.filter { $0.deletedAt == nil }, by: \.lessonID)
        for lesson in courses.flatMap(\.units).flatMap(\.lessons) {
            let prior = existing[lesson.id]
            let history = grouped[lesson.id] ?? []
            guard prior != nil || !history.isEmpty else { continue }
            let valid = Set(lesson.exercises.map(\.id))
            var updated = LessonProgress(lessonID: lesson.id,
                completedExerciseIDs: (prior?.completedExerciseIDs ?? []).intersection(valid),
                updatedAt: prior?.updatedAt ?? Date(timeIntervalSince1970: 0))
            for attempt in history.sorted(by: {
                if $0.createdAt == $1.createdAt { return $0.id.uuidString < $1.id.uuidString }
                return $0.createdAt < $1.createdAt
            }) {
                updated = recordAttempt(attempt, lesson: lesson, progress: updated)
            }
            updated.updatedAt = max(updated.updatedAt, prior?.updatedAt ?? updated.updatedAt)
            result[lesson.id] = updated
        }
        return result
    }

    public func correctCount(lesson: Lesson, progress: LessonProgress?) -> Int {
        Set(lesson.exercises.map(\.id)).intersection(progress?.correctExerciseIDs ?? []).count
    }
}
