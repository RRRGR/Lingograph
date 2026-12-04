import Foundation

public struct Mistake: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var original: String
    public var correction: String
    public var explanationJa: String

    public init(id: UUID = UUID(), original: String, correction: String, explanationJa: String) {
        self.id = id
        self.original = original
        self.correction = correction
        self.explanationJa = explanationJa
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case original
        case correction
        case explanationJa
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.original = try container.decode(String.self, forKey: .original)
        self.correction = try container.decode(String.self, forKey: .correction)
        self.explanationJa = try container.decode(String.self, forKey: .explanationJa)
    }
}

public struct CardDraft: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var front: String
    public var back: String
    public var language: Language

    public init(id: UUID = UUID(), front: String, back: String, language: Language) {
        self.id = id
        self.front = front
        self.back = back
        self.language = language
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case front
        case back
        case language
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.front = try container.decode(String.self, forKey: .front)
        self.back = try container.decode(String.self, forKey: .back)
        self.language = try container.decode(Language.self, forKey: .language)
    }
}

public struct GradingResult: Codable, Equatable, Sendable {
    public var recognizedText: String
    public var isCorrect: Bool
    public var score: Double
    public var correctedAnswer: String
    public var feedbackJa: String
    public var mistakes: [Mistake]
    public var cardsToCreate: [CardDraft]

    public init(
        recognizedText: String,
        isCorrect: Bool,
        score: Double,
        correctedAnswer: String,
        feedbackJa: String,
        mistakes: [Mistake],
        cardsToCreate: [CardDraft]
    ) {
        self.recognizedText = recognizedText
        self.isCorrect = isCorrect
        self.score = score
        self.correctedAnswer = correctedAnswer
        self.feedbackJa = feedbackJa
        self.mistakes = mistakes
        self.cardsToCreate = cardsToCreate
    }
}

public struct ChatLookupResult: Codable, Equatable, Sendable {
    public var input: String
    public var explanationLanguage: ChatExplanationLanguage
    public var meaning: String
    public var translation: String
    public var example: String
    public var exampleTranslation: String
    public var nuance: String
    public var detectedLanguage: Language
    public var cardCandidates: [CardDraft]

    public var meaningJa: String { meaning }
    public var translationJa: String { translation }
    public var exampleTranslationJa: String { exampleTranslation }
    public var nuanceJa: String { nuance }

    public init(
        input: String,
        explanationLanguage: ChatExplanationLanguage = .japanese,
        meaning: String? = nil,
        translation: String? = nil,
        exampleTranslation: String? = nil,
        nuance: String? = nil,
        meaningJa: String? = nil,
        translationJa: String? = nil,
        example: String,
        exampleTranslationJa: String? = nil,
        nuanceJa: String? = nil,
        detectedLanguage: Language,
        cardCandidates: [CardDraft]
    ) {
        self.input = input
        self.explanationLanguage = explanationLanguage
        self.meaning = meaning ?? meaningJa ?? ""
        self.translation = translation ?? translationJa ?? ""
        self.example = example
        self.exampleTranslation = exampleTranslation ?? exampleTranslationJa ?? ""
        self.nuance = nuance ?? nuanceJa ?? ""
        self.detectedLanguage = detectedLanguage
        self.cardCandidates = cardCandidates
    }

    private enum CodingKeys: String, CodingKey {
        case input
        case explanationLanguage
        case meaning
        case translation
        case example
        case exampleTranslation
        case nuance
        case detectedLanguage
        case cardCandidates
        case meaningJa
        case translationJa
        case exampleTranslationJa
        case nuanceJa
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.input = try container.decode(String.self, forKey: .input)
        self.explanationLanguage = try container.decodeIfPresent(ChatExplanationLanguage.self, forKey: .explanationLanguage) ?? .japanese
        self.meaning = try container.decodeIfPresent(String.self, forKey: .meaning)
            ?? container.decodeIfPresent(String.self, forKey: .meaningJa)
            ?? ""
        self.translation = try container.decodeIfPresent(String.self, forKey: .translation)
            ?? container.decodeIfPresent(String.self, forKey: .translationJa)
            ?? ""
        self.example = try container.decode(String.self, forKey: .example)
        self.exampleTranslation = try container.decodeIfPresent(String.self, forKey: .exampleTranslation)
            ?? container.decodeIfPresent(String.self, forKey: .exampleTranslationJa)
            ?? ""
        self.nuance = try container.decodeIfPresent(String.self, forKey: .nuance)
            ?? container.decodeIfPresent(String.self, forKey: .nuanceJa)
            ?? ""
        self.detectedLanguage = try container.decode(Language.self, forKey: .detectedLanguage)
        self.cardCandidates = try container.decode([CardDraft].self, forKey: .cardCandidates)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(input, forKey: .input)
        try container.encode(explanationLanguage, forKey: .explanationLanguage)
        try container.encode(meaning, forKey: .meaning)
        try container.encode(translation, forKey: .translation)
        try container.encode(example, forKey: .example)
        try container.encode(exampleTranslation, forKey: .exampleTranslation)
        try container.encode(nuance, forKey: .nuance)
        try container.encode(detectedLanguage, forKey: .detectedLanguage)
        try container.encode(cardCandidates, forKey: .cardCandidates)
    }
}

public enum ChatExplanationLanguage: String, CaseIterable, Codable, Identifiable, Sendable {
    case japanese
    case cantonese
    case german
    case korean
    case swedish
    case finnish
    case english

    public var id: String { rawValue }

    public var displayNameJa: String {
        switch self {
        case .japanese: "日本語"
        case .cantonese: "広東語"
        case .german: "ドイツ語"
        case .korean: "韓国語"
        case .swedish: "スウェーデン語"
        case .finnish: "フィンランド語"
        case .english: "英語"
        }
    }

    public func promptDescription(preferredLanguage: Language?) -> String {
        switch self {
        case .japanese:
            "Japanese"
        case .cantonese:
            "Cantonese"
        case .german:
            "German"
        case .korean:
            "Korean"
        case .swedish:
            "Swedish"
        case .finnish:
            "Finnish"
        case .english:
            "English"
        }
    }
}
