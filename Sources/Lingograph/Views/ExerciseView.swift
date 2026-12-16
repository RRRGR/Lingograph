import SwiftUI

public struct ExerciseView: View {
    @EnvironmentObject private var store: AppStore
    public var lesson: Lesson
    public var exercise: Exercise
    public var nextExerciseTitle: String?
    public var goToNextExercise: (() -> Void)?
    public var nextLessonTitle: String?
    public var goToNextLesson: (() -> Void)?

    @State private var inputMode: AnswerInputMode = .handwriting
    @State private var gradingMode: GradingMode = .ai
    @State private var typedAnswer = ""
    @State private var recognizedText = ""
    @State private var drawingData: Data?
    @State private var gradingResult: GradingResult?
    @State private var isSubmitting = false
    @State private var errorMessage: String?

    public init(
        lesson: Lesson,
        exercise: Exercise,
        nextExerciseTitle: String? = nil,
        goToNextExercise: (() -> Void)? = nil,
        nextLessonTitle: String? = nil,
        goToNextLesson: (() -> Void)? = nil
    ) {
        self.lesson = lesson
        self.exercise = exercise
        self.nextExerciseTitle = nextExerciseTitle
        self.goToNextExercise = goToNextExercise
        self.nextLessonTitle = nextLessonTitle
        self.goToNextLesson = goToNextLesson
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(exercise.promptJa)
                    .font(.title3.bold())

                if let context = lesson.exercisePreparedForGrading(exercise).contextText {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("問題の本文").font(.headline)
                        Text(context).textSelection(.enabled)
                        SpeechButton(text: context, language: lesson.language)
                    }
                }
                if let audio = exercise.audioText {
                    HStack {
                        Text("音声を聞いて書き取る")
                        SpeechButton(text: audio, language: lesson.language)
                    }
                }
                if exercise.type == .guidedWriting {
                    Text("自由作文はAI採点が必要です。AI採点が使えない場合は採点せず、模範解答を参考にしてください。")
                        .font(.caption).foregroundStyle(.secondary)
                }

                Picker("入力", selection: $inputMode) {
                    ForEach(AnswerInputMode.allCases) { mode in
                        Text(mode.titleJa).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                if exercise.type == .guidedWriting {
                    if !store.hasGeminiAPIKey {
                        Text("設定からAI採点用のAPIキーを登録できます。採点なしの練習は学習履歴に記録されません。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    DisclosureGroup("模範解答（書いた後に確認）") {
                        Text(exercise.expectedAnswers.first ?? "").textSelection(.enabled)
                    }
                } else {
                    Picker("採点", selection: $gradingMode) {
                        ForEach(GradingMode.allCases) { mode in
                            Text(mode.titleJa).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                if inputMode == .handwriting {
                    HandwritingAnswerView(recognizedText: $recognizedText, drawingData: $drawingData)
                        .frame(minHeight: 320)
                } else {
                    TextEditor(text: $typedAnswer)
                        .frame(minHeight: 180)
                        .padding(8)
                        .background(.thinMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }

                Button {
                    Task { await submit() }
                } label: {
                    Label(isSubmitting ? "採点中" : "提出", systemImage: "checkmark.circle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(isSubmitting || (exercise.type == .guidedWriting && !store.hasGeminiAPIKey) || (inputMode == .keyboard ? typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty : (drawingData == nil && recognizedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)))

                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }

                if let gradingResult {
                    GradingResultPanel(result: gradingResult) {
                        store.createCards(
                            from: gradingResult.cardsToCreate,
                            source: .lesson(lessonID: lesson.id, exerciseID: exercise.id)
                        )
                    }
                }

                if let gradingResult, !gradingResult.isCorrect {
                    Text("修正してもう一度提出するか、あとで復習してください。")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                ExerciseNavigationButtons(
                    nextExerciseTitle: nextExerciseTitle,
                    goToNextExercise: goToNextExercise,
                    nextLessonTitle: nextLessonTitle,
                    goToNextLesson: goToNextLesson
                )
            }
            .padding()
        }
        .navigationTitle("Exercise")
        .id(exercise.id)
        .onAppear {
            if !store.hasGeminiAPIKey { gradingMode = .ocr }
        }
        .onChange(of: exercise.id) { _, _ in
            resetAnswerState()
        }
    }

    private func submit() async {
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        do {
            gradingResult = try await store.submitAttempt(
                lesson: lesson,
                exercise: exercise,
                inputMode: inputMode,
                gradingMode: exercise.type == .guidedWriting ? .ai : gradingMode,
                answerText: inputMode == .keyboard ? typedAnswer : recognizedText,
                drawingData: inputMode == .handwriting ? drawingData : nil
            )
        } catch {
            errorMessage = "採点に失敗しました: \(error.localizedDescription)"
        }
    }

    private func resetAnswerState() {
        typedAnswer = ""
        recognizedText = ""
        drawingData = nil
        gradingResult = nil
        isSubmitting = false
        errorMessage = nil
    }
}

private struct ExerciseNavigationButtons: View {
    var nextExerciseTitle: String?
    var goToNextExercise: (() -> Void)?
    var nextLessonTitle: String?
    var goToNextLesson: (() -> Void)?

    var body: some View {
        VStack(spacing: 10) {
            if let nextExerciseTitle, let goToNextExercise {
                Button {
                    goToNextExercise()
                } label: {
                    Label("次のExercise: \(nextExerciseTitle)", systemImage: "arrow.right.circle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }

            if let nextLessonTitle, let goToNextLesson {
                Button {
                    goToNextLesson()
                } label: {
                    Label("次のLesson: \(nextLessonTitle)", systemImage: "book.pages")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
    }
}

public struct GradingResultPanel: View {
    public var result: GradingResult
    public var createCards: () -> Void

    public init(result: GradingResult, createCards: @escaping () -> Void) {
        self.result = result
        self.createCards = createCards
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(result.isCorrect ? "正解" : "要復習", systemImage: result.isCorrect ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                    .font(.headline)
                    .foregroundStyle(result.isCorrect ? .green : .orange)
                Spacer()
                Text("\(Int(result.score * 100))%")
                    .font(.headline.monospacedDigit())
            }

            LabeledContent("採点対象の文字", value: result.recognizedText)
            LabeledContent("修正文", value: result.correctedAnswer)
            Text(result.feedbackJa)
                .foregroundStyle(.secondary)

            if !result.mistakes.isEmpty {
                Divider()
                ForEach(result.mistakes) { mistake in
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(mistake.original) → \(mistake.correction)")
                            .font(.subheadline.bold())
                        Text(mistake.explanationJa)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if !result.cardsToCreate.isEmpty {
                Button {
                    createCards()
                } label: {
                    Label("カード化", systemImage: "plus.rectangle.on.rectangle")
                }
                .buttonStyle(.bordered)
            }
        }
        .padding()
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}
