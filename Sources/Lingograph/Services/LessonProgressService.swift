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

/// Evidence of repeated practice, not certification of mastery or unseen transfer.
public struct LessonPracticeEvidence: Equatable, Sendable {
    public var exerciseCount: Int
    public var attemptedIDs: Set<String>
    public var latestCorrectIDs: Set<String>
    public var delayedCorrectIDs: Set<String>
    public var readyForDelayedRetryIDs: Set<String>

    public var hasPracticedAll: Bool { exerciseCount > 0 && attemptedIDs.count == exerciseCount }
    public var hasAllLatestCorrect: Bool { exerciseCount > 0 && latestCorrectIDs.count == exerciseCount }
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

    /// An item has delayed practice evidence only if a correct retry occurs at least
    /// seven elapsed days after the beginning of the current correct streak.
    /// Deleted, future-dated, wrong-lesson and unknown-exercise attempts do not count.
    /// A later error resets the streak; the historical completion count remains separate.
    public func practiceEvidence(lesson: Lesson, attempts: [Attempt], progress: LessonProgress? = nil, now: Date = Date()) -> LessonPracticeEvidence {
        let ids = Set(lesson.exercises.map(\.id))
        let interval: TimeInterval = 7 * 24 * 60 * 60
        let relevant = attempts.filter {
            $0.lessonID == lesson.id && ids.contains($0.exerciseID) &&
            $0.deletedAt == nil && $0.createdAt <= now
        }
        let grouped = Dictionary(grouping: relevant, by: \.exerciseID)
        var result = LessonPracticeEvidence(exerciseCount: ids.count,
            attemptedIDs: (progress?.lessonID == lesson.id ? progress?.completedExerciseIDs ?? [] : []).intersection(ids).union(grouped.keys),
            latestCorrectIDs: [], delayedCorrectIDs: [], readyForDelayedRetryIDs: [])
        for (id, history) in grouped {
            var firstCorrect: Date?
            var latestCorrect: Date?
            for attempt in history.sorted(by: {
                if $0.createdAt == $1.createdAt { return $0.id.uuidString < $1.id.uuidString }
                return $0.createdAt < $1.createdAt
            }) {
                if attempt.gradingResult.isCorrect {
                    if firstCorrect == nil { firstCorrect = attempt.createdAt }
                    latestCorrect = attempt.createdAt
                } else {
                    firstCorrect = nil
                    latestCorrect = nil
                }
            }
            guard let start = firstCorrect, let last = latestCorrect else { continue }
            result.latestCorrectIDs.insert(id)
            if last.timeIntervalSince(start) >= interval {
                result.delayedCorrectIDs.insert(id)
            } else if now.timeIntervalSince(start) >= interval {
                result.readyForDelayedRetryIDs.insert(id)
            }
        }
        return result
    }

    public func correctCount(lesson: Lesson, progress: LessonProgress?) -> Int {
        Set(lesson.exercises.map(\.id)).intersection(progress?.correctExerciseIDs ?? []).count
    }
}
