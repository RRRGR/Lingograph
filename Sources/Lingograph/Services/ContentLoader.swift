import Foundation

public enum ContentLoaderError: Error, Equatable {
    case missingContentDirectory(URL)
    case invalidUnitReference(lessonID: String, unitID: String)
    case emptyExercises(lessonID: String)
    case emptyExpectedAnswers(exerciseID: String)
    case languageMismatch(lessonID: String)
    case levelMismatch(lessonID: String)
}

public struct ContentManifest: Codable, Equatable, Sendable {
    public var language: Language
    public var level: CEFRLevel
    public var units: [Unit]

    public init(language: Language, level: CEFRLevel, units: [Unit]) {
        self.language = language
        self.level = level
        self.units = units
    }
}

public struct ContentLoader: Sendable {
    private let decoder: JSONDecoder

    public init(decoder: JSONDecoder = JSONDecoder.lingographContentDecoder) {
        self.decoder = decoder
    }

    public func loadContent(rootURL: URL) throws -> [Course] {
        guard FileManager.default.fileExists(atPath: rootURL.path) else {
            throw ContentLoaderError.missingContentDirectory(rootURL)
        }

        var unitsByLanguage: [Language: [Unit]] = [:]

        for language in Language.courseLanguages {
            for level in CEFRLevel.allCases {
                let levelURL = rootURL
                    .appendingPathComponent(language.rawValue)
                    .appendingPathComponent(level.rawValue)
                guard FileManager.default.fileExists(atPath: levelURL.path) else { continue }

                let fileURLs = try FileManager.default.contentsOfDirectory(
                    at: levelURL,
                    includingPropertiesForKeys: nil
                )
                .filter { $0.pathExtension == "json" }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }

                for fileURL in fileURLs {
                    let data = try Data(contentsOf: fileURL)
                    let manifest = try decoder.decode(ContentManifest.self, from: data)
                    try validate(manifest)
                    unitsByLanguage[language, default: []].append(contentsOf: manifest.units)
                }
            }
        }

        return Language.courseLanguages.map { language in
            let units = unitsByLanguage[language, default: []].sorted {
                if $0.level.sortIndex == $1.level.sortIndex {
                    return $0.id < $1.id
                }
                return $0.level.sortIndex < $1.level.sortIndex
            }
            let levels = Array(Set(units.map(\.level))).sorted { $0.sortIndex < $1.sortIndex }
            return Course(
                id: "\(language.rawValue)-course",
                language: language,
                titleJa: "\(language.displayNameJa)コース",
                levels: levels,
                units: units
            )
        }
    }

    public func validate(_ manifest: ContentManifest) throws {
        for unit in manifest.units {
            guard unit.language == manifest.language else {
                throw ContentLoaderError.languageMismatch(lessonID: unit.id)
            }
            guard unit.level == manifest.level else {
                throw ContentLoaderError.levelMismatch(lessonID: unit.id)
            }

            for lesson in unit.lessons {
                guard lesson.unitID == unit.id else {
                    throw ContentLoaderError.invalidUnitReference(lessonID: lesson.id, unitID: lesson.unitID)
                }
                guard lesson.language == manifest.language else {
                    throw ContentLoaderError.languageMismatch(lessonID: lesson.id)
                }
                guard lesson.level == manifest.level else {
                    throw ContentLoaderError.levelMismatch(lessonID: lesson.id)
                }
                guard !lesson.exercises.isEmpty else {
                    throw ContentLoaderError.emptyExercises(lessonID: lesson.id)
                }

                for exercise in lesson.exercises {
                    guard exercise.language == manifest.language else {
                        throw ContentLoaderError.languageMismatch(lessonID: lesson.id)
                    }
                    guard exercise.level == manifest.level else {
                        throw ContentLoaderError.levelMismatch(lessonID: lesson.id)
                    }
                    guard !exercise.expectedAnswers.isEmpty else {
                        throw ContentLoaderError.emptyExpectedAnswers(exerciseID: exercise.id)
                    }
                }
            }
        }
    }
}

extension JSONDecoder {
    public static var lingographContentDecoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

extension JSONEncoder {
    public static var lingographContentEncoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}
