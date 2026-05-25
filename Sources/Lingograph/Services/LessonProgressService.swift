import Foundation

public struct LessonProgress: Codable, Equatable, Sendable {
    public var lessonID: String
    public var completedExerciseIDs: Set<String>
    public var isCompleted: Bool

    public init(lessonID: String, completedExerciseIDs: Set<String> = [], isCompleted: Bool = false) {
        self.lessonID = lessonID
        self.completedExerciseIDs = completedExerciseIDs
        self.isCompleted = isCompleted
    }
}

public struct LessonProgressService: Sendable {
    public init() {}

    public func recordAttempt(_ attempt: Attempt, lesson: Lesson, progress: LessonProgress?) -> LessonProgress {
        var updated = progress ?? LessonProgress(lessonID: lesson.id)
        updated.completedExerciseIDs.insert(attempt.exerciseID)
        let exerciseIDs = Set(lesson.exercises.map(\.id))
        updated.isCompleted = exerciseIDs.isSubset(of: updated.completedExerciseIDs)
        return updated
    }
}
