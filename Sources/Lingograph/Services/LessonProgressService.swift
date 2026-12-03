import Foundation

public struct LessonProgress: Codable, Equatable, Sendable {
    public var lessonID: String
    public var completedExerciseIDs: Set<String>
    public var isCompleted: Bool
    public var updatedAt: Date

    public init(
        lessonID: String,
        completedExerciseIDs: Set<String> = [],
        isCompleted: Bool = false,
        updatedAt: Date = Date()
    ) {
        self.lessonID = lessonID
        self.completedExerciseIDs = completedExerciseIDs
        self.isCompleted = isCompleted
        self.updatedAt = updatedAt
    }

    private enum CodingKeys: String, CodingKey {
        case lessonID = "lessonId"
        case completedExerciseIDs = "completedExerciseIds"
        case isCompleted
        case updatedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.lessonID = try container.decode(String.self, forKey: .lessonID)
        self.completedExerciseIDs = try container.decodeIfPresent(Set<String>.self, forKey: .completedExerciseIDs) ?? []
        self.isCompleted = try container.decodeIfPresent(Bool.self, forKey: .isCompleted) ?? false
        self.updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
    }
}

public struct LessonProgressService: Sendable {
    public init() {}

    public func recordAttempt(_ attempt: Attempt, lesson: Lesson, progress: LessonProgress?) -> LessonProgress {
        var updated = progress ?? LessonProgress(lessonID: lesson.id)
        updated.completedExerciseIDs.insert(attempt.exerciseID)
        let exerciseIDs = Set(lesson.exercises.map(\.id))
        updated.isCompleted = exerciseIDs.isSubset(of: updated.completedExerciseIDs)
        updated.updatedAt = Date()
        return updated
    }
}
