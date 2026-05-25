import Foundation

public enum Language: String, CaseIterable, Codable, Identifiable, Sendable {
    case cantonese
    case german
    case korean
    case swedish
    case english

    public var id: String { rawValue }

    public var displayNameJa: String {
        switch self {
        case .cantonese: "広東語"
        case .german: "ドイツ語"
        case .korean: "韓国語"
        case .swedish: "スウェーデン語"
        case .english: "英語"
        }
    }

    public static var courseLanguages: [Language] {
        [.cantonese, .german, .korean, .swedish]
    }
}

public enum CEFRLevel: String, CaseIterable, Codable, Identifiable, Sendable {
    case a0
    case a1
    case a2
    case b1
    case b2
    case c1
    case c2

    public var id: String { rawValue }
    public var displayName: String { rawValue.uppercased() }

    public var sortIndex: Int {
        switch self {
        case .a0: 0
        case .a1: 1
        case .a2: 2
        case .b1: 3
        case .b2: 4
        case .c1: 5
        case .c2: 6
        }
    }
}

public struct Course: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var language: Language
    public var titleJa: String
    public var levels: [CEFRLevel]
    public var units: [Unit]

    public init(id: String, language: Language, titleJa: String, levels: [CEFRLevel], units: [Unit]) {
        self.id = id
        self.language = language
        self.titleJa = titleJa
        self.levels = levels
        self.units = units
    }
}

public struct Unit: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var language: Language
    public var level: CEFRLevel
    public var titleJa: String
    public var lessons: [Lesson]

    public init(id: String, language: Language, level: CEFRLevel, titleJa: String, lessons: [Lesson]) {
        self.id = id
        self.language = language
        self.level = level
        self.titleJa = titleJa
        self.lessons = lessons
    }
}

public struct Lesson: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var language: Language
    public var level: CEFRLevel
    public var unitID: String
    public var titleJa: String
    public var goalJa: String
    public var lessonSections: [LessonSection]
    public var targetGrammar: [String]
    public var targetVocab: [VocabularyItem]
    public var exercises: [Exercise]

    public init(
        id: String,
        language: Language,
        level: CEFRLevel,
        unitID: String,
        titleJa: String,
        goalJa: String,
        lessonSections: [LessonSection],
        targetGrammar: [String],
        targetVocab: [VocabularyItem],
        exercises: [Exercise]
    ) {
        self.id = id
        self.language = language
        self.level = level
        self.unitID = unitID
        self.titleJa = titleJa
        self.goalJa = goalJa
        self.lessonSections = lessonSections
        self.targetGrammar = targetGrammar
        self.targetVocab = targetVocab
        self.exercises = exercises
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case language
        case level
        case unitID = "unitId"
        case titleJa
        case goalJa
        case lessonSections
        case targetGrammar
        case targetVocab
        case exercises
    }
}

public struct LessonSection: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var titleJa: String
    public var bodyJa: String
    public var examples: [ExampleSentence]

    public init(id: String, titleJa: String, bodyJa: String, examples: [ExampleSentence]) {
        self.id = id
        self.titleJa = titleJa
        self.bodyJa = bodyJa
        self.examples = examples
    }
}

public struct ExampleSentence: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var text: String
    public var translationJa: String
    public var reading: String?

    public init(id: String, text: String, translationJa: String, reading: String? = nil) {
        self.id = id
        self.text = text
        self.translationJa = translationJa
        self.reading = reading
    }
}

public enum ExerciseType: String, Codable, Sendable {
    case handwritingAnswer = "handwriting_answer"
}

public enum AnswerInputMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case handwriting
    case keyboard

    public var id: String { rawValue }

    public var titleJa: String {
        switch self {
        case .handwriting: "手書き"
        case .keyboard: "キーボード"
        }
    }
}

public enum GradingMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case ai
    case ocr

    public var id: String { rawValue }

    public var titleJa: String {
        switch self {
        case .ai: "AI採点"
        case .ocr: "OCR採点"
        }
    }
}

public struct Exercise: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var type: ExerciseType
    public var language: Language
    public var level: CEFRLevel
    public var promptJa: String
    public var expectedAnswers: [String]
    public var acceptableAnswers: [String]
    public var grading: GradingSpec
    public var targetVocab: [String]
    public var targetGrammar: [String]

    public init(
        id: String,
        type: ExerciseType,
        language: Language,
        level: CEFRLevel,
        promptJa: String,
        expectedAnswers: [String],
        acceptableAnswers: [String],
        grading: GradingSpec,
        targetVocab: [String],
        targetGrammar: [String]
    ) {
        self.id = id
        self.type = type
        self.language = language
        self.level = level
        self.promptJa = promptJa
        self.expectedAnswers = expectedAnswers
        self.acceptableAnswers = acceptableAnswers
        self.grading = grading
        self.targetVocab = targetVocab
        self.targetGrammar = targetGrammar
    }
}

public struct GradingSpec: Codable, Equatable, Sendable {
    public var checks: [String]
    public var allowMinorTypos: Bool

    public init(checks: [String], allowMinorTypos: Bool) {
        self.checks = checks
        self.allowMinorTypos = allowMinorTypos
    }
}

public struct VocabularyItem: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var language: Language
    public var term: String
    public var reading: String?
    public var meaningJa: String
    public var example: String
    public var exampleTranslationJa: String
    public var level: CEFRLevel
    public var exampleReading: String?

    public init(
        id: String,
        language: Language,
        term: String,
        reading: String?,
        meaningJa: String,
        example: String,
        exampleTranslationJa: String,
        level: CEFRLevel,
        exampleReading: String? = nil
    ) {
        self.id = id
        self.language = language
        self.term = term
        self.reading = reading
        self.meaningJa = meaningJa
        self.example = example
        self.exampleTranslationJa = exampleTranslationJa
        self.level = level
        self.exampleReading = exampleReading
    }
}

public struct Card: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var language: Language
    public var front: String
    public var back: String
    public var source: CardSource
    public var createdAt: Date
    public var intervalDays: Int
    public var easeFactor: Double
    public var dueAt: Date
    public var lapses: Int

    public init(
        id: UUID = UUID(),
        language: Language,
        front: String,
        back: String,
        source: CardSource,
        createdAt: Date = Date(),
        intervalDays: Int = 0,
        easeFactor: Double = 2.5,
        dueAt: Date = Date(),
        lapses: Int = 0
    ) {
        self.id = id
        self.language = language
        self.front = front
        self.back = back
        self.source = source
        self.createdAt = createdAt
        self.intervalDays = intervalDays
        self.easeFactor = easeFactor
        self.dueAt = dueAt
        self.lapses = lapses
    }
}

public enum CardSource: Codable, Equatable, Sendable {
    case lesson(lessonID: String, exerciseID: String?)
    case mistake(attemptID: UUID)
    case chat(query: String)
    case manual
}

public struct Attempt: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var lessonID: String
    public var exerciseID: String
    public var inputMode: AnswerInputMode
    public var submittedAnswer: String
    public var gradingResult: GradingResult
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        lessonID: String,
        exerciseID: String,
        inputMode: AnswerInputMode,
        submittedAnswer: String,
        gradingResult: GradingResult,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.lessonID = lessonID
        self.exerciseID = exerciseID
        self.inputMode = inputMode
        self.submittedAnswer = submittedAnswer
        self.gradingResult = gradingResult
        self.createdAt = createdAt
    }
}

public enum ReviewRating: String, Codable, CaseIterable, Identifiable, Sendable {
    case again
    case hard
    case good
    case easy

    public var id: String { rawValue }
}

public struct ReviewLog: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var cardID: UUID
    public var rating: ReviewRating
    public var reviewedAt: Date
    public var previousIntervalDays: Int
    public var newIntervalDays: Int
    public var nextReviewAt: Date

    public init(
        id: UUID = UUID(),
        cardID: UUID,
        rating: ReviewRating,
        reviewedAt: Date,
        previousIntervalDays: Int,
        newIntervalDays: Int,
        nextReviewAt: Date
    ) {
        self.id = id
        self.cardID = cardID
        self.rating = rating
        self.reviewedAt = reviewedAt
        self.previousIntervalDays = previousIntervalDays
        self.newIntervalDays = newIntervalDays
        self.nextReviewAt = nextReviewAt
    }
}
