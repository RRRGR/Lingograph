import XCTest
@testable import Lingograph

final class LessonProgressTests: XCTestCase {
    func testLessonProgressCompletesAfterAllExercisesCorrect() {
        let lesson = Lesson(
            id: "lesson",
            language: .german,
            level: .a0,
            unitID: "unit",
            titleJa: "title",
            goalJa: "goal",
            lessonSections: [],
            targetGrammar: [],
            targetVocab: [],
            exercises: [
                sampleExercise(id: "ex1"),
                sampleExercise(id: "ex2")
            ]
        )
        let service = LessonProgressService()
        let result = GradingResult(
            recognizedText: "Hallo",
            isCorrect: true,
            score: 1,
            correctedAnswer: "Hallo",
            feedbackJa: "OK",
            mistakes: [],
            cardsToCreate: []
        )

        let first = service.recordAttempt(
            Attempt(lessonID: lesson.id, exerciseID: "ex1", inputMode: .keyboard, submittedAnswer: "Hallo", gradingResult: result),
            lesson: lesson,
            progress: nil
        )
        XCTAssertFalse(first.isCompleted)

        let second = service.recordAttempt(
            Attempt(lessonID: lesson.id, exerciseID: "ex2", inputMode: .keyboard, submittedAnswer: "Hallo", gradingResult: result),
            lesson: lesson,
            progress: first
        )
        XCTAssertTrue(second.isCompleted)
        XCTAssertEqual(second.completedExerciseIDs, ["ex1", "ex2"])
        XCTAssertEqual(second.correctExerciseIDs, ["ex1", "ex2"])
        var wrong = result
        wrong.isCorrect = false
        wrong.score = 0
        let retry = service.recordAttempt(Attempt(lessonID: lesson.id, exerciseID: "ex2", inputMode: .keyboard, submittedAnswer: "?", gradingResult: wrong), lesson: lesson, progress: second)
        XCTAssertFalse(retry.isCompleted)
        XCTAssertEqual(retry.correctExerciseIDs, ["ex1"])
        XCTAssertEqual(retry.completedExerciseIDs.count, 2)
    }

    func testLocalGradingPreservesGermanCaseAndWordBoundaries() {
        var exercise = sampleExercise()
        exercise.expectedAnswers = ["Ich lese ein Buch."]
        exercise.acceptableAnswers = []
        XCTAssertTrue(LocalAnswerGrader.grade(exercise: exercise, recognizedText: "Ich  lese ein Buch").isCorrect)
        XCTAssertFalse(LocalAnswerGrader.grade(exercise: exercise, recognizedText: "Ich lese ein buch").isCorrect)
        XCTAssertFalse(LocalAnswerGrader.grade(exercise: exercise, recognizedText: "Ichlese ein Buch").isCorrect)
    }

    func testCantoneseExerciseAddsJyutpingForGrading() {
        let exercise = Exercise(
            id: "ex1",
            type: .handwritingAnswer,
            language: .cantonese,
            level: .a0,
            promptJa: "「こんにちは。」を広東語で書いてください。",
            expectedAnswers: ["你好。"],
            acceptableAnswers: ["你好"],
            grading: GradingSpec(checks: ["語句", "文字"], allowMinorTypos: true),
            targetVocab: ["你好"],
            targetGrammar: ["短いあいさつ文"]
        )
        let lesson = Lesson(
            id: "lesson",
            language: .cantonese,
            level: .a0,
            unitID: "unit",
            titleJa: "title",
            goalJa: "goal",
            lessonSections: [
                LessonSection(
                    id: "intro",
                    titleJa: "intro",
                    bodyJa: "body",
                    examples: [
                        ExampleSentence(id: "ex", text: "你好。", translationJa: "こんにちは。", reading: "nei5 hou2")
                    ]
                )
            ],
            targetGrammar: ["短いあいさつ文"],
            targetVocab: [
                VocabularyItem(
                    id: "vocab",
                    language: .cantonese,
                    term: "你好",
                    reading: "nei5 hou2",
                    meaningJa: "こんにちは",
                    example: "你好。",
                    exampleTranslationJa: "こんにちは。",
                    level: .a0,
                    exampleReading: "nei5 hou2"
                )
            ],
            exercises: [exercise]
        )

        let prepared = lesson.exercisePreparedForGrading(exercise)

        XCTAssertTrue(prepared.acceptableAnswers.contains("nei5 hou2"))
        XCTAssertTrue(prepared.grading.checks.contains("Jyutping"))
    }

    func testCantoneseVocabularyReadingIsNotAcceptedForFullSentence() {
        let exercise = Exercise(
            id: "sentence",
            type: .handwritingAnswer,
            language: .cantonese,
            level: .a0,
            promptJa: "私は水を飲みます。",
            expectedAnswers: ["我飲水。"],
            acceptableAnswers: [],
            grading: GradingSpec(checks: ["意味"], allowMinorTypos: false),
            targetVocab: ["水"],
            targetGrammar: ["語順"]
        )
        let lesson = Lesson(
            id: "lesson",
            language: .cantonese,
            level: .a0,
            unitID: "unit",
            titleJa: "飲み物",
            goalJa: "飲み物を伝える",
            lessonSections: [],
            targetGrammar: ["語順"],
            targetVocab: [
                VocabularyItem(id: "water", language: .cantonese, term: "水",
                    reading: "seoi2", meaningJa: "水", example: "我飲水。",
                    exampleTranslationJa: "私は水を飲みます。", level: .a0,
                    exampleReading: "ngo5 jam2 seoi2")
            ],
            exercises: [exercise]
        )
        let prepared = lesson.exercisePreparedForGrading(exercise)
        XCTAssertFalse(prepared.acceptableAnswers.contains("seoi2"))
        XCTAssertTrue(prepared.acceptableAnswers.contains("ngo5 jam2 seoi2"))
        XCTAssertFalse(LocalAnswerGrader.grade(exercise: prepared, recognizedText: "seoi2").isCorrect)
        XCTAssertTrue(LocalAnswerGrader.grade(exercise: prepared, recognizedText: "ngo5 jam2 seoi2").isCorrect)
    }

    func testCantoneseExerciseAddsJyutpingFromMatchingExampleForGrading() {
        let exercise = Exercise(
            id: "ex1",
            type: .handwritingAnswer,
            language: .cantonese,
            level: .a0,
            promptJa: "「私は広東語を学びます。」を広東語で書いてください。",
            expectedAnswers: ["我學廣東話。"],
            acceptableAnswers: ["我學廣東話"],
            grading: GradingSpec(checks: ["意味", "文字"], allowMinorTypos: true),
            targetVocab: [],
            targetGrammar: ["語順"]
        )
        let lesson = Lesson(
            id: "lesson",
            language: .cantonese,
            level: .a0,
            unitID: "unit",
            titleJa: "title",
            goalJa: "goal",
            lessonSections: [
                LessonSection(
                    id: "intro",
                    titleJa: "intro",
                    bodyJa: "body",
                    examples: [
                        ExampleSentence(
                            id: "ex",
                            text: "我學廣東話。",
                            translationJa: "私は広東語を学びます。",
                            reading: "ngo5 hok6 gwong2 dung1 waa2"
                        )
                    ]
                )
            ],
            targetGrammar: ["語順"],
            targetVocab: [],
            exercises: [exercise]
        )

        let prepared = lesson.exercisePreparedForGrading(exercise)

        XCTAssertTrue(prepared.acceptableAnswers.contains("ngo5 hok6 gwong2 dung1 waa2"))
        XCTAssertTrue(prepared.grading.checks.contains("Jyutping"))
    }
}

func sampleExercise(id: String = "exercise") -> Exercise {
    Exercise(
        id: id,
        type: .handwritingAnswer,
        language: .german,
        level: .a0,
        promptJa: "「こんにちは」を書いてください。",
        expectedAnswers: ["Hallo"],
        acceptableAnswers: ["Hallo."],
        grading: GradingSpec(checks: ["語句"], allowMinorTypos: true),
        targetVocab: ["Hallo"],
        targetGrammar: ["短い文"]
    )
}
