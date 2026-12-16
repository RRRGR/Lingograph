import Foundation

public enum Language: String, CaseIterable, Codable, Identifiable, Sendable {
    case cantonese
    case german
    case korean
    case swedish
    case finnish
    case english
    case japanese

    public var id: String { rawValue }

    public var displayNameJa: String {
        switch self {
        case .cantonese: "広東語"
        case .german: "ドイツ語"
        case .korean: "韓国語"
        case .swedish: "スウェーデン語"
        case .finnish: "フィンランド語"
        case .english: "英語"
        case .japanese: "日本語"
        }
    }

    public static var courseLanguages: [Language] {
        [.cantonese, .german, .korean, .swedish, .finnish]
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
    public var learningPlan: LessonLearningPlan?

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
        exercises: [Exercise],
        learningPlan: LessonLearningPlan? = nil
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
        self.learningPlan = learningPlan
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
        case learningPlan
    }
}

/// A spelling/form, rather than a lemma or a claim of mastery.
public struct LearningWordForm: Identifiable, Codable, Equatable, Sendable {
    public var key: String
    public var display: String
    public var meaningJa: String
    public var reading: String?
    public var lexemeIds: [String]? = nil
    public var id: String { key }
}

public struct ControlledReading: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var text: String
    public var translationJa: String
    public var reading: String?
    public var tokens: [String]
    public var vocabulary: [LearningWordForm]
    public var plannedKnownTokens: Int
    public var beforePrepKnownTokens: Int

    public func knownTokenCount(knownForms: Set<String>) -> Int {
        tokens.filter { knownForms.contains($0) }.count
    }

    public func coverage(knownForms: Set<String>) -> Double {
        guard !tokens.isEmpty else { return 0 }
        return Double(knownTokenCount(knownForms: knownForms)) / Double(tokens.count)
    }
}

public struct GrammarConcept: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var titleJa: String
    public var prerequisiteIds: [String]
    public var dependencyStatus: String
    public var dependencyReasonJa: String? = nil
}

/// Draft teaching metadata. Missing attributes are unknown, not inferred negatives.
public struct MorphologicalAnalysis: Codable, Equatable, Sendable {
    public var grammaticalCase: String?
    public var number: String?
    public var gender: String?
    public var person: Int?
    public var tense: String?
    public var verbForm: String?
    public var mood: String?
    public var voice: String?
    public var degree: String?
    public var definiteness: String?
    public var speechLevel: String?
    public var politeness: String?
    public var relativeTime: String?
    public var formRole: String?
    public var construction: String?
    public var discourseRole: String?
    public var precedingSound: String?
    public var ending: String?
    public var agreementPerson: Int?
    public var agreementNumber: String?
    public var possessorPerson: Int?
    public var possessorNumber: String?
    public var partOfSpeech: String?

    private enum CodingKeys: String, CodingKey {
        case grammaticalCase = "case"
        case number, gender, person, tense, verbForm, mood, voice, degree, definiteness
        case speechLevel, politeness, relativeTime, formRole, construction, discourseRole
        case precedingSound, ending, agreementPerson, agreementNumber, possessorPerson, possessorNumber, partOfSpeech
    }
}

public struct FormMorphology: Codable, Equatable, Sendable {
    public var analyses: [MorphologicalAnalysis]
    public var unmappedLabels: [String]
    public var status: String
}

public struct LexicalForm: Identifiable, Codable, Equatable, Sendable {
    public var key: String
    public var display: String
    public var features: String
    public var reading: String?
    public var morphology: FormMorphology? = nil
    public var id: String { key }
}

public struct Lexeme: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var lemma: String
    public var partOfSpeech: String
    public var senseId: String
    public var meaningJa: String
    public var forms: [LexicalForm]
    public var lexicalFeatures: [String: String]? = nil
}

public struct SkillPracticeGroup: Codable, Equatable, Sendable, Identifiable {
    public var skill: String
    public var exerciseIds: [String]
    public var id: String { skill }

    public var titleJa: String {
        switch skill {
        case "controlled_writing": "記述・再現"
        case "language_form": "語形・文法"
        case "dictation": "書き取り"
        case "reading": "読解"
        case "guided_writing": "ガイド付き作文"
        default: skill
        }
    }
}

public struct TransferSelfCheck: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var promptJa: String
    public var criteriaJa: String
    public var sampleAnswer: String
}

public struct PronunciationExample: Codable, Equatable, Sendable {
    public var text: String
    public var noteJa: String
}

public struct PronunciationActivity: Codable, Equatable, Sendable, Identifiable {
    public var id: String
    public var titleJa: String
    public var instructionJa: String
    public var examples: [PronunciationExample]
}

public struct LessonSkillPlan: Codable, Equatable, Sendable {
    public var goalJa: String
    public var reviewStatus: String
    public var practiceGroups: [SkillPracticeGroup]
    public var unassessedSkills: [String]
    public var transferTask: TransferSelfCheck?
    public var pronunciation: [PronunciationActivity]
}

public struct LessonLearningPlan: Codable, Equatable, Sendable {
    public var grammarKey: String
    public var prerequisiteLessonIds: [String]
    public var introducedForms: [LearningWordForm]
    public var readings: [ControlledReading]
    public var grammarConcepts: [GrammarConcept]? = nil
    public var lexemes: [Lexeme]? = nil
    public var skillPlan: LessonSkillPlan? = nil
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
    case dictation
    case cloze
    case correction
    case readingComprehension = "reading_comprehension"
    case guidedWriting = "guided_writing"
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
    public var contextText: String?
    public var audioText: String?
    public var grammarIDs: [String]?

    private enum CodingKeys: String, CodingKey {
        case id, type, language, level, promptJa, expectedAnswers, acceptableAnswers
        case grading, targetVocab, targetGrammar, contextText, audioText
        case grammarIDs = "grammarIds"
    }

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
        targetGrammar: [String],
        contextText: String? = nil,
        audioText: String? = nil,
        grammarIDs: [String]? = nil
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
        self.contextText = contextText
        self.audioText = audioText
        self.grammarIDs = grammarIDs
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

public struct Deck: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String
    public var parentID: UUID?
    public var dailyNewLimit: Int
    public var dailyReviewLimit: Int
    public var createdAt: Date
    public var updatedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID = UUID(),
        name: String,
        parentID: UUID? = nil,
        dailyNewLimit: Int = 20,
        dailyReviewLimit: Int = 100,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.name = name
        self.parentID = parentID
        self.dailyNewLimit = dailyNewLimit
        self.dailyReviewLimit = dailyReviewLimit
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case parentID = "parentId"
        case dailyNewLimit
        case dailyReviewLimit
        case createdAt
        case updatedAt
        case deletedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.name = try container.decode(String.self, forKey: .name)
        self.parentID = try container.decodeIfPresent(UUID.self, forKey: .parentID)
        self.dailyNewLimit = try container.decodeIfPresent(Int.self, forKey: .dailyNewLimit) ?? 20
        self.dailyReviewLimit = try container.decodeIfPresent(Int.self, forKey: .dailyReviewLimit) ?? 100
        self.createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        self.updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? self.createdAt
        self.deletedAt = try container.decodeIfPresent(Date.self, forKey: .deletedAt)
    }
}

public enum CardKind: String, CaseIterable, Codable, Identifiable, Sendable {
    case basic
    case reverse
    case cloze

    public var id: String { rawValue }

    public var titleJa: String {
        switch self {
        case .basic: "基本"
        case .reverse: "リバース"
        case .cloze: "穴埋め"
        }
    }
}

public enum CardStudyState: String, Codable, CaseIterable, Identifiable, Sendable {
    case new
    case learning
    case review
    case relearning

    public var id: String { rawValue }

    public var titleJa: String {
        switch self {
        case .new: "新規"
        case .learning: "学習中"
        case .review: "復習"
        case .relearning: "再学習"
        }
    }
}

public struct MediaAttachment: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var fileName: String
    public var kind: MediaKind

    public init(id: UUID = UUID(), fileName: String, kind: MediaKind) {
        self.id = id
        self.fileName = fileName
        self.kind = kind
    }
}

public enum MediaKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case audio
    case image

    public var id: String { rawValue }
}

public struct Note: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var language: Language
    public var fields: [String: String]
    public var tags: [String]
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        language: Language,
        fields: [String: String],
        tags: [String] = [],
        createdAt: Date = Date()
    ) {
        self.id = id
        self.language = language
        self.fields = fields
        self.tags = tags
        self.createdAt = createdAt
    }
}

public struct Card: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var noteID: UUID?
    public var deckID: UUID?
    public var language: Language
    public var front: String
    public var back: String
    public var source: CardSource
    public var kind: CardKind
    public var tags: [String]
    public var media: [MediaAttachment]
    public var createdAt: Date
    public var intervalDays: Int
    public var easeFactor: Double
    public var dueAt: Date
    public var lapses: Int
    public var state: CardStudyState
    public var updatedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID = UUID(),
        noteID: UUID? = nil,
        deckID: UUID? = nil,
        language: Language,
        front: String,
        back: String,
        source: CardSource,
        kind: CardKind = .basic,
        tags: [String] = [],
        media: [MediaAttachment] = [],
        createdAt: Date = Date(),
        intervalDays: Int = 0,
        easeFactor: Double = 2.5,
        dueAt: Date = Date(),
        lapses: Int = 0,
        state: CardStudyState = .new,
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.noteID = noteID
        self.deckID = deckID
        self.language = language
        self.front = front
        self.back = back
        self.source = source
        self.kind = kind
        self.tags = tags
        self.media = media
        self.createdAt = createdAt
        self.intervalDays = intervalDays
        self.easeFactor = easeFactor
        self.dueAt = dueAt
        self.lapses = lapses
        self.state = state
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case noteID = "noteId"
        case deckID = "deckId"
        case language
        case front
        case back
        case source
        case kind
        case tags
        case media
        case createdAt
        case intervalDays
        case easeFactor
        case dueAt
        case lapses
        case state
        case updatedAt
        case deletedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.noteID = try container.decodeIfPresent(UUID.self, forKey: .noteID)
        self.deckID = try container.decodeIfPresent(UUID.self, forKey: .deckID)
        self.language = try container.decode(Language.self, forKey: .language)
        self.front = try container.decode(String.self, forKey: .front)
        self.back = try container.decode(String.self, forKey: .back)
        self.source = try container.decode(CardSource.self, forKey: .source)
        self.kind = try container.decodeIfPresent(CardKind.self, forKey: .kind) ?? .basic
        self.tags = try container.decodeIfPresent([String].self, forKey: .tags) ?? []
        self.media = try container.decodeIfPresent([MediaAttachment].self, forKey: .media) ?? []
        self.createdAt = try container.decode(Date.self, forKey: .createdAt)
        self.intervalDays = try container.decode(Int.self, forKey: .intervalDays)
        self.easeFactor = try container.decode(Double.self, forKey: .easeFactor)
        self.dueAt = try container.decode(Date.self, forKey: .dueAt)
        self.lapses = try container.decodeIfPresent(Int.self, forKey: .lapses) ?? 0
        self.state = try container.decodeIfPresent(CardStudyState.self, forKey: .state) ?? (intervalDays == 0 ? .new : .review)
        self.updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? self.createdAt
        self.deletedAt = try container.decodeIfPresent(Date.self, forKey: .deletedAt)
    }
}

public enum CardSource: Codable, Equatable, Sendable {
    case lesson(lessonID: String, exerciseID: String?)
    case mistake(attemptID: UUID)
    case chat(query: String)
    case manual

    private enum CodingKeys: String, CodingKey {
        case lesson
        case mistake
        case chat
        case manual
    }

    private enum LessonCodingKeys: String, CodingKey {
        case lessonID = "lessonId"
        case exerciseID = "exerciseId"
    }

    private enum MistakeCodingKeys: String, CodingKey {
        case attemptID = "attemptId"
    }

    private enum ChatCodingKeys: String, CodingKey {
        case query
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if container.contains(.lesson) {
            let values = try container.nestedContainer(keyedBy: LessonCodingKeys.self, forKey: .lesson)
            self = .lesson(
                lessonID: try values.decode(String.self, forKey: .lessonID),
                exerciseID: try values.decodeIfPresent(String.self, forKey: .exerciseID)
            )
        } else if container.contains(.mistake) {
            let values = try container.nestedContainer(keyedBy: MistakeCodingKeys.self, forKey: .mistake)
            self = .mistake(attemptID: try values.decode(UUID.self, forKey: .attemptID))
        } else if container.contains(.chat) {
            let values = try container.nestedContainer(keyedBy: ChatCodingKeys.self, forKey: .chat)
            self = .chat(query: try values.decode(String.self, forKey: .query))
        } else if container.contains(.manual) {
            self = .manual
        } else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Unknown card source")
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .lesson(let lessonID, let exerciseID):
            var values = container.nestedContainer(keyedBy: LessonCodingKeys.self, forKey: .lesson)
            try values.encode(lessonID, forKey: .lessonID)
            try values.encodeIfPresent(exerciseID, forKey: .exerciseID)
        case .mistake(let attemptID):
            var values = container.nestedContainer(keyedBy: MistakeCodingKeys.self, forKey: .mistake)
            try values.encode(attemptID, forKey: .attemptID)
        case .chat(let query):
            var values = container.nestedContainer(keyedBy: ChatCodingKeys.self, forKey: .chat)
            try values.encode(query, forKey: .query)
        case .manual:
            try container.encode([String: String](), forKey: .manual)
        }
    }
}

public struct Attempt: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var lessonID: String
    public var exerciseID: String
    public var inputMode: AnswerInputMode
    public var submittedAnswer: String
    public var gradingResult: GradingResult
    public var createdAt: Date
    public var updatedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID = UUID(),
        lessonID: String,
        exerciseID: String,
        inputMode: AnswerInputMode,
        submittedAnswer: String,
        gradingResult: GradingResult,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.lessonID = lessonID
        self.exerciseID = exerciseID
        self.inputMode = inputMode
        self.submittedAnswer = submittedAnswer
        self.gradingResult = gradingResult
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case lessonID = "lessonId"
        case exerciseID = "exerciseId"
        case inputMode
        case submittedAnswer
        case gradingResult
        case createdAt
        case updatedAt
        case deletedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.lessonID = try container.decode(String.self, forKey: .lessonID)
        self.exerciseID = try container.decode(String.self, forKey: .exerciseID)
        self.inputMode = try container.decode(AnswerInputMode.self, forKey: .inputMode)
        self.submittedAnswer = try container.decode(String.self, forKey: .submittedAnswer)
        self.gradingResult = try container.decode(GradingResult.self, forKey: .gradingResult)
        self.createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        self.updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? self.createdAt
        self.deletedAt = try container.decodeIfPresent(Date.self, forKey: .deletedAt)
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

    private enum CodingKeys: String, CodingKey {
        case id
        case cardID = "cardId"
        case rating
        case reviewedAt
        case previousIntervalDays
        case newIntervalDays
        case nextReviewAt
    }
}

public struct StudyOptions: Codable, Equatable, Sendable {
    public var dailyNewLimit: Int
    public var dailyReviewLimit: Int
    public var learningAgainMinutes: Int
    public var relearningAgainMinutes: Int
    public var updatedAt: Date

    public init(
        dailyNewLimit: Int = 20,
        dailyReviewLimit: Int = 100,
        learningAgainMinutes: Int = 10,
        relearningAgainMinutes: Int = 10,
        updatedAt: Date = Date()
    ) {
        self.dailyNewLimit = dailyNewLimit
        self.dailyReviewLimit = dailyReviewLimit
        self.learningAgainMinutes = learningAgainMinutes
        self.relearningAgainMinutes = relearningAgainMinutes
        self.updatedAt = updatedAt
    }

    private enum CodingKeys: String, CodingKey {
        case dailyNewLimit
        case dailyReviewLimit
        case learningAgainMinutes
        case relearningAgainMinutes
        case updatedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.dailyNewLimit = try container.decodeIfPresent(Int.self, forKey: .dailyNewLimit) ?? 20
        self.dailyReviewLimit = try container.decodeIfPresent(Int.self, forKey: .dailyReviewLimit) ?? 100
        self.learningAgainMinutes = try container.decodeIfPresent(Int.self, forKey: .learningAgainMinutes) ?? 10
        self.relearningAgainMinutes = try container.decodeIfPresent(Int.self, forKey: .relearningAgainMinutes) ?? 10
        self.updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
    }
}

public enum SyncEntityKind: String, Codable, CaseIterable, Sendable {
    case deck
    case card
    case reviewLog
    case attempt
    case lessonProgress
    case studyOptions
}

public struct SyncTombstone: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var entityKind: SyncEntityKind
    public var entityID: String
    public var deletedAt: Date

    public init(entityKind: SyncEntityKind, entityID: String, deletedAt: Date = Date()) {
        self.entityKind = entityKind
        self.entityID = entityID
        self.deletedAt = deletedAt
        self.id = "\(entityKind.rawValue):\(entityID)"
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case entityKind
        case entityID = "entityId"
        case deletedAt
    }
}

public struct SyncMetadata: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var deviceID: UUID
    public var serverBaseURLString: String
    public var lastSyncedAt: Date?
    public var lastErrorMessage: String?

    public init(
        isEnabled: Bool = false,
        deviceID: UUID = UUID(),
        serverBaseURLString: String = "",
        lastSyncedAt: Date? = nil,
        lastErrorMessage: String? = nil
    ) {
        self.isEnabled = isEnabled
        self.deviceID = deviceID
        self.serverBaseURLString = serverBaseURLString
        self.lastSyncedAt = lastSyncedAt
        self.lastErrorMessage = lastErrorMessage
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled
        case deviceID = "deviceId"
        case serverBaseURLString = "serverBaseUrlString"
        case lastSyncedAt
        case lastErrorMessage
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
        self.deviceID = try container.decodeIfPresent(UUID.self, forKey: .deviceID) ?? UUID()
        self.serverBaseURLString = try container.decodeIfPresent(String.self, forKey: .serverBaseURLString) ?? ""
        self.lastSyncedAt = try container.decodeIfPresent(Date.self, forKey: .lastSyncedAt)
        self.lastErrorMessage = try container.decodeIfPresent(String.self, forKey: .lastErrorMessage)
    }
}

public struct ReviewStats: Equatable, Sendable {
    public var totalCards: Int
    public var newCards: Int
    public var learningCards: Int
    public var reviewCards: Int
    public var dueCards: Int
    public var totalReviews: Int
    public var correctReviews: Int

    public var correctRate: Double {
        guard totalReviews > 0 else { return 0 }
        return Double(correctReviews) / Double(totalReviews)
    }
}

public enum CardSortOrder: String, CaseIterable, Identifiable, Sendable {
    case dueSoonest
    case newest
    case front
    case interval

    public var id: String { rawValue }

    public var titleJa: String {
        switch self {
        case .dueSoonest: "期限順"
        case .newest: "新しい順"
        case .front: "表面順"
        case .interval: "間隔順"
        }
    }
}

public struct CardSearchQuery: Equatable, Sendable {
    public var text: String
    public var deckID: UUID?
    public var tag: String?
    public var language: Language?
    public var state: CardStudyState?
    public var sortOrder: CardSortOrder

    public init(
        text: String = "",
        deckID: UUID? = nil,
        tag: String? = nil,
        language: Language? = nil,
        state: CardStudyState? = nil,
        sortOrder: CardSortOrder = .dueSoonest
    ) {
        self.text = text
        self.deckID = deckID
        self.tag = tag
        self.language = language
        self.state = state
        self.sortOrder = sortOrder
    }
}
