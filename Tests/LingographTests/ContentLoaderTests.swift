import XCTest
@testable import Lingograph

final class ContentLoaderTests: XCTestCase {
    func testLoadsAllLanguageAndLevelSampleContent() throws {
        let courses = try ContentLoader().loadContent(rootURL: contentRootURL())

        XCTAssertEqual(courses.count, 5)
        for language in Language.courseLanguages {
            let course = try XCTUnwrap(courses.first { $0.language == language })
            XCTAssertFalse(course.units.isEmpty)
            XCTAssertTrue(Set(course.units.map(\.level)).isSuperset(of: Set([.a0, .a1, .a2])))
        }
        XCTAssertNil(courses.first { $0.language == .english })
    }

    func testContentIDsAreConsistentAndLessonsContainExercises() throws {
        let courses = try ContentLoader().loadContent(rootURL: contentRootURL())
        let lessons = courses.flatMap(\.units).flatMap(\.lessons)

        XCTAssertFalse(lessons.isEmpty)

        for course in courses {
            for unit in course.units {
                XCTAssertEqual(unit.language, course.language)
                for lesson in unit.lessons {
                    XCTAssertEqual(lesson.unitID, unit.id)
                    XCTAssertEqual(lesson.language, unit.language)
                    XCTAssertEqual(lesson.level, unit.level)
                    XCTAssertFalse(lesson.exercises.isEmpty)
                }
            }
        }
    }

    func testExercisesHaveExpectedAnswersAndDoNotDependOnHints() throws {
        let courses = try ContentLoader().loadContent(rootURL: contentRootURL())
        let exercises = courses.flatMap(\.units).flatMap(\.lessons).flatMap(\.exercises)

        XCTAssertFalse(exercises.isEmpty)
        for exercise in exercises {
            if exercise.type == .dictation { XCTAssertFalse((exercise.audioText ?? "").isEmpty) }
            if exercise.type == .readingComprehension { XCTAssertFalse((exercise.contextText ?? "").isEmpty) }
            XCTAssertFalse(exercise.expectedAnswers.isEmpty)
        }

        let jsonURLs = try allContentJSONURLs()
        for jsonURL in jsonURLs {
            let raw = try String(contentsOf: jsonURL)
            XCTAssertFalse(raw.contains("\"hints\""), "\(jsonURL.path) should not define hints")
        }
    }

    func testRebuiltCurriculumHasUniqueIDsAndCumulativePractice() throws {
        let courses = try ContentLoader().loadContent(rootURL: contentRootURL())
        let units = courses.flatMap(\.units)
        let lessons = units.flatMap(\.lessons)
        let exercises = lessons.flatMap(\.exercises)
        let vocabulary = lessons.flatMap(\.targetVocab)
        let ids = units.map(\.id) + lessons.map(\.id) + exercises.map(\.id) + vocabulary.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
        for course in courses {
            let requiredLevels: Set<CEFRLevel> = [.a0, .a1, .a2, .b1, .b2]
            XCTAssertTrue(Set(course.levels).isSuperset(of: requiredLevels))
            for level in requiredLevels {
                let levelLessons = course.units.filter { $0.level == level }.flatMap(\.lessons)
                XCTAssertGreaterThanOrEqual(levelLessons.count, 6)
            }
        }
        for lesson in lessons {
            XCTAssertFalse(lesson.goalJa.isEmpty)
            XCTAssertGreaterThanOrEqual(lesson.lessonSections.count, 4)
            XCTAssertNotNil(lesson.learningPlan)
            if lesson.learningPlan?.readings.isEmpty == true {
                XCTAssertGreaterThanOrEqual(lesson.targetVocab.count, 3)
            } else {
                XCTAssertGreaterThanOrEqual(lesson.learningPlan?.readings.count ?? 0, 2)
            }
            XCTAssertGreaterThanOrEqual(lesson.exercises.count, 3)
            if lesson.level != .a0 {
                XCTAssertTrue(lesson.exercises.contains { $0.promptJa.hasPrefix("【復習：") || $0.promptJa.hasPrefix("【累積復習：") })
            }
        }
    }

    func testAllReadersHaveVerifiedCoverageAndLearnerCoverageIsIndependent() throws {
        let courses = try ContentLoader().loadContent(rootURL: contentRootURL())
        let readings = courses.flatMap(\.units).flatMap(\.lessons)
            .flatMap { $0.learningPlan?.readings ?? [] }
        XCTAssertGreaterThanOrEqual(readings.count, 50)
        for reading in readings {
            XCTAssertEqual(reading.coverage(knownForms: []), 0)
            XCTAssertEqual(reading.coverage(knownForms: Set(reading.tokens)), 1)
            XCTAssertGreaterThanOrEqual(Double(reading.plannedKnownTokens) / Double(reading.tokens.count), 0.98)
        }
    }

    func testV4ConceptsLexemesAndExerciseTypesDecode() throws {
        let courses = try ContentLoader().loadContent(rootURL: contentRootURL())
        let lessons = courses.flatMap(\.units).flatMap(\.lessons)
        let exercises = lessons.flatMap(\.exercises)
        XCTAssertEqual(lessons.count, 180)
        XCTAssertEqual(exercises.filter { $0.type == .dictation }.count, 450)
        XCTAssertTrue(exercises.contains { $0.type == .cloze })
        XCTAssertTrue(exercises.contains { $0.type == .guidedWriting })
        XCTAssertTrue(lessons.contains { !($0.learningPlan?.lexemes ?? []).isEmpty })
        XCTAssertTrue(exercises.contains { !($0.grammarIDs ?? []).isEmpty })
        XCTAssertTrue(lessons.flatMap { $0.learningPlan?.grammarConcepts ?? [] }.contains { !$0.prerequisiteIds.isEmpty })
        let concepts = lessons.flatMap { $0.learningPlan?.grammarConcepts ?? [] }
        XCTAssertEqual(concepts.filter { $0.dependencyStatus == "editorial_draft" }.count, 109)
        XCTAssertTrue(concepts.filter { $0.dependencyStatus == "editorial_draft" }.allSatisfy { $0.dependencyReasonJa != nil })
        let forms = lessons.flatMap { $0.learningPlan?.lexemes ?? [] }.flatMap(\.forms)
        XCTAssertTrue(forms.contains { $0.morphology?.analyses.contains(where: { $0.grammaticalCase == "partitive" }) == true })
    }

    func testV5SkillPlansCoverExistingExercisesWithoutScoringSelfChecks() throws {
        let courses = try ContentLoader().loadContent(rootURL: contentRootURL())
        let lessons = courses.flatMap(\.units).flatMap(\.lessons)
        let plans = lessons.compactMap { $0.learningPlan?.skillPlan }
        XCTAssertEqual(plans.count, 180)
        XCTAssertEqual(plans.compactMap(\.transferTask).count, 25)
        XCTAssertEqual(plans.flatMap(\.pronunciation).count, 15)
        XCTAssertEqual(lessons.flatMap(\.exercises).count, 2325)
        for lesson in lessons {
            let plan = try XCTUnwrap(lesson.learningPlan?.skillPlan)
            XCTAssertEqual(plan.goalJa, lesson.goalJa)
            XCTAssertEqual(Set(plan.practiceGroups.flatMap(\.exerciseIds)), Set(lesson.exercises.map(\.id)))
            XCTAssertTrue(plan.unassessedSkills.contains("spoken_interaction"))
        }
        var units = try XCTUnwrap(courses.first).units
        units[0].lessons[0].learningPlan?.skillPlan?.practiceGroups[0].exerciseIds.append("unknown")
        XCTAssertThrowsError(try ContentLoader().validateLearningOrder(units))
    }

    func testRejectsForwardGrammarPrerequisite() throws {
        let course = try XCTUnwrap(ContentLoader().loadContent(rootURL: contentRootURL()).first)
        var units = course.units
        let laterID = units[0].lessons[1].id
        units[0].lessons[0].learningPlan?.prerequisiteLessonIds = [laterID]
        XCTAssertThrowsError(try ContentLoader().validateLearningOrder(units))
    }

    func testRejectsUnintroducedReadingWordForm() throws {
        let course = try XCTUnwrap(ContentLoader().loadContent(rootURL: contentRootURL()).first)
        var units = course.units
        let index = try XCTUnwrap(units[0].lessons.firstIndex { $0.learningPlan?.readings.isEmpty == false })
        units[0].lessons[index].learningPlan?.readings[0].tokens.append("unintroduced-form")
        XCTAssertThrowsError(try ContentLoader().validateLearningOrder(units))
    }

    func testLoadsGrammarSyllabusUnits() throws {
        let courses = try ContentLoader().loadContent(rootURL: contentRootURL())

        for language in Language.courseLanguages {
            let course = try XCTUnwrap(courses.first { $0.language == language })
            let grammarLessons = course.units
                .flatMap(\.lessons)

            XCTAssertFalse(grammarLessons.isEmpty)
            XCTAssertTrue(grammarLessons.allSatisfy { !$0.targetGrammar.isEmpty })
        }
    }

    func testLoadsCantoneseReadings() throws {
        let courses = try ContentLoader().loadContent(rootURL: contentRootURL())
        let cantonese = try XCTUnwrap(courses.first { $0.language == .cantonese })
        let a0Lessons = cantonese.units
            .filter { $0.level == .a0 }
            .flatMap(\.lessons)

        XCTAssertFalse(a0Lessons.isEmpty)
        XCTAssertTrue(a0Lessons.contains { lesson in
            lesson.lessonSections
                .flatMap(\.examples)
                .contains { !($0.reading ?? "").isEmpty }
        })
    }

    func testLoadsB1AndB2WhenJSONExists() throws {
        let rootURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("lingograph-content-\(UUID().uuidString)")
        let germanB1 = rootURL.appendingPathComponent("german").appendingPathComponent("b1")
        let germanB2 = rootURL.appendingPathComponent("german").appendingPathComponent("b2")
        try FileManager.default.createDirectory(at: germanB1, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: germanB2, withIntermediateDirectories: true)

        try sampleManifest(language: "german", level: "b1", unitNumber: 1)
            .write(to: germanB1.appendingPathComponent("unit_01.json"), atomically: true, encoding: .utf8)
        try sampleManifest(language: "german", level: "b2", unitNumber: 2)
            .write(to: germanB2.appendingPathComponent("unit_01.json"), atomically: true, encoding: .utf8)

        let courses = try ContentLoader().loadContent(rootURL: rootURL)
        let german = try XCTUnwrap(courses.first { $0.language == .german })

        XCTAssertTrue(german.levels.contains(.b1))
        XCTAssertTrue(german.levels.contains(.b2))
        XCTAssertEqual(german.units.map(\.level), [.b1, .b2])
    }
}

func contentRootURL(file: StaticString = #filePath) -> URL {
    var url = URL(fileURLWithPath: "\(file)")
    while url.lastPathComponent != "Tests" {
        url.deleteLastPathComponent()
    }
    url.deleteLastPathComponent()
    return url.appendingPathComponent("content")
}

private func allContentJSONURLs() throws -> [URL] {
    let enumerator = FileManager.default.enumerator(
        at: contentRootURL(),
        includingPropertiesForKeys: nil
    )
    return enumerator?
        .compactMap { $0 as? URL }
        .filter { $0.pathExtension == "json" } ?? []
}

private func sampleManifest(language: String, level: String, unitNumber: Int) -> String {
    """
    {
      "language": "\(language)",
      "level": "\(level)",
      "units": [
        {
          "id": "\(language)-\(level)-unit-\(unitNumber)",
          "language": "\(language)",
          "level": "\(level)",
          "title_ja": "Unit \(unitNumber)",
          "lessons": [
            {
              "id": "\(language)-\(level)-lesson-\(unitNumber)",
              "language": "\(language)",
              "level": "\(level)",
              "unit_id": "\(language)-\(level)-unit-\(unitNumber)",
              "title_ja": "Lesson \(unitNumber)",
              "goal_ja": "Bレベル教材を読む",
              "lesson_sections": [],
              "target_grammar": ["文法"],
              "target_vocab": [],
              "exercises": [
                {
                  "id": "\(language)-\(level)-ex-\(unitNumber)",
                  "type": "handwriting_answer",
                  "language": "\(language)",
                  "level": "\(level)",
                  "prompt_ja": "答えてください。",
                  "expected_answers": ["Antwort"],
                  "acceptable_answers": [],
                  "grading": {
                    "checks": ["意味"],
                    "allow_minor_typos": true
                  },
                  "target_vocab": [],
                  "target_grammar": ["文法"]
                }
              ]
            }
          ]
        }
      ]
    }
    """
}
