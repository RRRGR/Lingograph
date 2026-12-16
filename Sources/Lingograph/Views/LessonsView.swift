import SwiftUI
import AVFoundation

public struct LessonsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var selectedLanguage: Language = .german
    @State private var selectedLevel: CEFRLevel = .a0
    @State private var selectedLesson: Lesson?
    @State private var detailPath: [String] = []
    @State private var compactPath: [LessonNavigationRoute] = []

    private var selectedCourse: Course? {
        store.courses.first { $0.language == selectedLanguage }
    }

    private var visibleUnits: [Unit] {
        selectedCourse?.units.filter { $0.level == selectedLevel } ?? []
    }

    private var availableLevels: [CEFRLevel] {
        let levels = selectedCourse?.levels ?? []
        return levels.isEmpty ? [.a0, .a1, .a2] : levels
    }

    private var visibleLessons: [Lesson] {
        visibleUnits.flatMap(\.lessons)
    }

    public init() {}

    public var body: some View {
        if let error = store.contentLoadError {
            ContentUnavailableView("教材の読み込みに失敗", systemImage: "exclamationmark.triangle", description: Text(error))
        } else if horizontalSizeClass == .compact {
            compactBody
        } else {
            splitBody
        }
    }

    private var splitBody: some View {
        NavigationSplitView {
            lessonPickerAndList { lesson in
                Button {
                    selectedLesson = lesson
                    detailPath.removeAll()
                } label: {
                    LessonRowView(lesson: lesson)
                }
                .buttonStyle(.plain)
            }
            .navigationTitle("Lessons")
            .onAppear { syncSelectedLevel() }
            .onChange(of: selectedLanguage) { _, _ in
                syncSelectedLevel()
                resetSelection()
            }
            .onChange(of: selectedLevel) { _, _ in resetSelection() }
        } detail: {
            NavigationStack(path: $detailPath) {
                if let selectedLesson {
                    LessonDetailView(
                        lesson: selectedLesson,
                        nextLessonTitle: nextLesson(after: selectedLesson)?.titleJa,
                        goToNextLesson: {
                            goToNextLesson(after: selectedLesson)
                        },
                        exerciseRow: { exercise in
                            AnyView(
                                Button(exercise.promptJa) {
                                    detailPath = [exercise.id]
                                }
                            )
                        }
                    )
                        .id(selectedLesson.id)
                        .navigationDestination(for: String.self) { exerciseID in
                            if let exercise = selectedLesson.exercises.first(where: { $0.id == exerciseID }) {
                                let nextExercise = nextExercise(after: exercise, in: selectedLesson)
                                ExerciseView(
                                    lesson: selectedLesson,
                                    exercise: exercise,
                                    nextExerciseTitle: nextExercise?.promptJa,
                                    goToNextExercise: nextExercise.map { next in
                                        { detailPath = [next.id] }
                                    },
                                    nextLessonTitle: nextLesson(after: selectedLesson)?.titleJa,
                                    goToNextLesson: {
                                        goToNextLesson(after: selectedLesson)
                                    }
                                )
                            } else {
                                ContentUnavailableView("問題が見つかりません", systemImage: "questionmark.folder")
                            }
                        }
                } else {
                    ContentUnavailableView("レッスンを選択", systemImage: "book", description: Text("言語とレベルを選び、レッスンを開いてください。"))
                }
            }
        }
    }

    private var compactBody: some View {
        NavigationStack(path: $compactPath) {
            lessonPickerAndList { lesson in
                NavigationLink(value: LessonNavigationRoute.lesson(lesson.id)) {
                    LessonRowView(lesson: lesson)
                }
            }
            .navigationTitle("Lessons")
            .onAppear { syncSelectedLevel() }
            .onChange(of: selectedLanguage) { _, _ in
                syncSelectedLevel()
                resetSelection()
            }
            .onChange(of: selectedLevel) { _, _ in resetSelection() }
            .navigationDestination(for: LessonNavigationRoute.self) { route in
                switch route {
                case .lesson(let lessonID):
                    if let lesson = lesson(withID: lessonID) {
                        compactLessonDetail(for: lesson)
                    } else {
                        ContentUnavailableView("レッスンが見つかりません", systemImage: "book.closed")
                    }
                case .exercise(let lessonID, let exerciseID):
                    if let lesson = lesson(withID: lessonID),
                       let exercise = lesson.exercises.first(where: { $0.id == exerciseID }) {
                        compactExerciseView(lesson: lesson, exercise: exercise)
                    } else {
                        ContentUnavailableView("問題が見つかりません", systemImage: "questionmark.folder")
                    }
                }
            }
        }
    }

    private func lessonPickerAndList<LessonRow: View>(
        @ViewBuilder lessonRow: @escaping (Lesson) -> LessonRow
    ) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 12) {
                Picker("言語", selection: $selectedLanguage) {
                    ForEach(store.courses.map(\.language)) { language in
                        Text(language.displayNameJa).tag(language)
                    }
                }
                .pickerStyle(.menu)

                Picker("レベル", selection: $selectedLevel) {
                    ForEach(availableLevels) { level in
                        Text(level.displayName).tag(level)
                    }
                }
                .pickerStyle(.segmented)
            }
            .padding()

            List {
                ForEach(visibleUnits) { unit in
                    Section {
                        ForEach(unit.lessons) { lesson in
                            lessonRow(lesson)
                        }
                    } header: {
                        Text(unit.titleJa)
                    }
                }
            }
        }
    }

    private func compactLessonDetail(for lesson: Lesson) -> some View {
        LessonDetailView(
            lesson: lesson,
            nextLessonTitle: nextLesson(after: lesson)?.titleJa,
            goToNextLesson: nextLesson(after: lesson).map { next in
                { compactPath = [.lesson(next.id)] }
            },
            exerciseRow: { exercise in
                AnyView(
                    NavigationLink(value: LessonNavigationRoute.exercise(lessonID: lesson.id, exerciseID: exercise.id)) {
                        Text(exercise.promptJa)
                    }
                )
            }
        )
        .id(lesson.id)
    }

    private func compactExerciseView(lesson: Lesson, exercise: Exercise) -> some View {
        let nextExercise = nextExercise(after: exercise, in: lesson)
        return ExerciseView(
            lesson: lesson,
            exercise: exercise,
            nextExerciseTitle: nextExercise?.promptJa,
            goToNextExercise: nextExercise.map { next in
                {
                    compactPath = [
                        .lesson(lesson.id),
                        .exercise(lessonID: lesson.id, exerciseID: next.id)
                    ]
                }
            },
            nextLessonTitle: nextLesson(after: lesson)?.titleJa,
            goToNextLesson: nextLesson(after: lesson).map { next in
                { compactPath = [.lesson(next.id)] }
            }
        )
        .id(exercise.id)
    }

    private func resetSelection() {
        selectedLesson = nil
        detailPath.removeAll()
        compactPath.removeAll()
    }

    private func syncSelectedLevel() {
        guard !availableLevels.contains(selectedLevel),
              let firstLevel = availableLevels.first else {
            return
        }
        selectedLevel = firstLevel
    }

    private func nextLesson(after lesson: Lesson) -> Lesson? {
        let lessons = selectedCourse?.units.flatMap(\.lessons) ?? []
        guard let index = lessons.firstIndex(where: { $0.id == lesson.id }) else { return nil }
        return lessons.dropFirst(index + 1).first
    }

    private func goToNextLesson(after lesson: Lesson) {
        guard let nextLesson = nextLesson(after: lesson) else { return }
        selectedLesson = nextLesson
        detailPath.removeAll()
    }

    private func lesson(withID lessonID: String) -> Lesson? {
        selectedCourse?.units.flatMap(\.lessons).first { $0.id == lessonID }
    }

    private func nextExercise(after exercise: Exercise, in lesson: Lesson) -> Exercise? {
        guard let index = lesson.exercises.firstIndex(where: { $0.id == exercise.id }) else {
            return nil
        }
        return lesson.exercises.dropFirst(index + 1).first
    }
}

private enum LessonNavigationRoute: Hashable {
    case lesson(String)
    case exercise(lessonID: String, exerciseID: String)
}

private struct LessonRowView: View {
    @EnvironmentObject private var store: AppStore
    var lesson: Lesson

    private var attemptedCount: Int {
        let attempted = store.progressByLessonID[lesson.id]?.completedExerciseIDs ?? []
        return lesson.exercises.filter { attempted.contains($0.id) }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(lesson.titleJa)
                .font(.headline)
                .foregroundStyle(.primary)
            Text(lesson.goalJa)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            Text("回答済み \(attemptedCount)/\(lesson.exercises.count) · 正答 \(store.progressService.correctCount(lesson: lesson, progress: store.progressByLessonID[lesson.id]))")
                .font(.caption)
                .foregroundStyle(.secondary)
            if !lesson.targetGrammar.isEmpty {
                Text(lesson.targetGrammar.joined(separator: " / "))
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 4)
    }
}

public struct LessonDetailView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showTranslations = true
    @State private var showKnownForms = false

    private var knownForms: Set<String> { store.knownForms(for: lesson.language) }

    private func toggleKnown(_ form: LearningWordForm) {
        store.toggleKnownForm(form.key, language: lesson.language)
    }

    private func prerequisiteLessons(_ plan: LessonLearningPlan) -> [Lesson] {
        let ids = Set(plan.prerequisiteLessonIds)
        return store.courses.filter { $0.language == lesson.language }
            .flatMap(\.units).flatMap(\.lessons).filter { ids.contains($0.id) }
    }

    private func hasAnsweredAll(_ prerequisite: Lesson) -> Bool {
        let correct = store.progressByLessonID[prerequisite.id]?.correctExerciseIDs ?? []
        return !prerequisite.exercises.isEmpty && Set(prerequisite.exercises.map(\.id)).isSubset(of: correct)
    }

    @ViewBuilder
    private func formRow(_ form: LearningWordForm) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(form.display).font(.headline)
                if let reading = form.reading { Text(reading).font(.caption.monospaced()) }
                Text(form.meaningJa).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                toggleKnown(form)
            } label: {
                Label(knownForms.contains(form.key) ? "既知" : "未登録",
                      systemImage: knownForms.contains(form.key) ? "checkmark.circle.fill" : "circle")
                    .labelStyle(.titleAndIcon)
            }
            .buttonStyle(.borderless)
            .accessibilityHint("タップして既知語形の登録を切り替えます")
        }
    }

    @ViewBuilder
    private func readingSection(_ reading: ControlledReading, number: Int) -> some View {
        let ratio = reading.coverage(knownForms: knownForms)
        Section("読解 \(number)") {
            VStack(alignment: .leading, spacing: 8) {
                Text("自己申告の既知語形率：\(ratio.formatted(.percent.precision(.fractionLength(0))))")
                    .font(.headline)
                ProgressView(value: ratio)
                Text("\(reading.knownTokenCount(knownForms: knownForms))/\(reading.tokens.count) 語形（出現回数）")
                    .font(.caption)
                Text(ratio >= 0.98 ? "98%の目安に到達。訳を隠して読みましょう。" : "まだ98%未満です。語形を確認してから読むか、注釈付きで挑戦しましょう。")
                    .font(.subheadline)
                Text("教材上の導入済み：\(reading.plannedKnownTokens)/\(reading.tokens.count)。本人の習得とは別です。")
                    .font(.caption).foregroundStyle(.secondary)
                Text(reading.text).font(.body).lineSpacing(6)
                    .textSelection(.enabled)
                SpeechButton(text: reading.text, language: lesson.language)
                if showTranslations {
                    if let readingText = reading.reading { Text(readingText).font(.caption.monospaced()) }
                    Text(reading.translationJa).foregroundStyle(.secondary)
                }
            }
            DisclosureGroup("語形を確認・登録（未登録 \(reading.vocabulary.filter { !knownForms.contains($0.key) }.count)）") {
                ForEach(reading.vocabulary) { form in
                    formRow(form)
                }
            }
        }
    }
    public var lesson: Lesson
    public var nextLessonTitle: String?
    public var goToNextLesson: (() -> Void)?
    public var exerciseRow: ((Exercise) -> AnyView)?

    public init(
        lesson: Lesson,
        nextLessonTitle: String? = nil,
        goToNextLesson: (() -> Void)? = nil,
        exerciseRow: ((Exercise) -> AnyView)? = nil
    ) {
        self.lesson = lesson
        self.nextLessonTitle = nextLessonTitle
        self.goToNextLesson = goToNextLesson
        self.exerciseRow = exerciseRow
    }

    public var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text(lesson.titleJa)
                        .font(.title2.bold())
                    Text(lesson.goalJa)
                        .foregroundStyle(.secondary)
                }
            }

            let evidence = store.progressService.practiceEvidence(lesson: lesson, attempts: store.attempts,
                progress: store.progressByLessonID[lesson.id])
            Section("練習と定着の目安") {
                LabeledContent("回答済み", value: "\(evidence.attemptedIDs.count)/\(evidence.exerciseCount)")
                LabeledContent("直近の回答が正解", value: "\(evidence.latestCorrectIDs.count)/\(evidence.exerciseCount)")
                LabeledContent("7日以上空けて再正答", value: "\(evidence.delayedCorrectIDs.count)/\(evidence.exerciseCount)")
                Text("同じ問題での再正答を記録します。未見問題の習得やCEFR到達を証明するものではありません。")
                    .font(.caption).foregroundStyle(.secondary)
                if !evidence.readyForDelayedRetryIDs.isEmpty {
                    DisclosureGroup("時間を空けた復習候補（\(evidence.readyForDelayedRetryIDs.count)問）") {
                        ForEach(lesson.exercises.filter { evidence.readyForDelayedRetryIDs.contains($0.id) }) { exercise in
                            if let exerciseRow {
                                exerciseRow(exercise)
                            } else {
                                NavigationLink(exercise.promptJa, value: exercise.id)
                            }
                        }
                    }
                }
            }
            if let skillPlan = lesson.learningPlan?.skillPlan {
                Section("Can-do・技能別の練習") {
                    Text(skillPlan.goalJa).font(.headline)
                    ForEach(skillPlan.practiceGroups) { group in
                        let ids = Set(group.exerciseIds)
                        LabeledContent(group.titleJa, value: "\(ids.intersection(evidence.latestCorrectIDs).count)/\(ids.count)問正解")
                    }
                    if !skillPlan.unassessedSkills.isEmpty {
                        Text("会話・発話・意味を理解する聴解は、この課の正答率から判定しません。書き取りは音声の文字化の練習です。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                if let task = skillPlan.transferTask {
                    Section("Can-do 応用課題（自己確認）") {
                        Text(task.promptJa)
                        Text("確認する点：\(task.criteriaJa)").font(.caption)
                        Text("先に自分で答えを考え、書くか話してから例と比べてください。")
                            .font(.caption).foregroundStyle(.secondary)
                        DisclosureGroup("回答例を見る") {
                            Text(task.sampleAnswer).textSelection(.enabled)
                            SpeechButton(text: task.sampleAnswer, language: lesson.language)
                        }
                        Text("自己確認用の草稿です。正答履歴や完了判定には加算しません。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                if !skillPlan.pronunciation.isEmpty {
                    Section("発音の基礎・聞いてまねる") {
                        Text("文字・音を比べ、読み上げを聞き、自分の声で繰り返す練習です。端末の合成音声は母語話者の録音ではなく、発音を自動採点しません。")
                            .font(.caption).foregroundStyle(.secondary)
                        ForEach(skillPlan.pronunciation) { activity in
                            DisclosureGroup(activity.titleJa) {
                                Text(activity.instructionJa)
                                ForEach(activity.examples, id: \.text) { example in
                                    HStack {
                                        VStack(alignment: .leading) {
                                            Text(example.text).font(.headline)
                                            Text(example.noteJa).font(.caption).foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        SpeechButton(text: example.text, language: lesson.language)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Section("学習モード") {
                Toggle("例文の訳と読みを表示", isOn: $showTranslations)
                Text("オフにして、音声と例文から意味を思い出してみましょう。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if let plan = lesson.learningPlan, !plan.prerequisiteLessonIds.isEmpty {
                Section("先に学ぶ文法・レッスン") {
                    ForEach(prerequisiteLessons(plan)) { prerequisite in
                        Label("\(prerequisite.level.displayName) \(prerequisite.titleJa)",
                              systemImage: hasAnsweredAll(prerequisite) ? "checkmark.circle" : "circle")
                    }
                    Text("未正答の前提課を先に学ぶことを推奨します。正答状況は長期定着の保証ではありません。")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            ForEach(lesson.lessonSections) { section in
                Section(section.titleJa) {
                    Text(section.bodyJa)
                        .lineSpacing(4)
                    ForEach(section.examples) { example in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(example.text)
                                    .font(.headline)
                                Spacer()
                                SpeechButton(text: example.text, language: lesson.language)
                            }
                            if showTranslations, let reading = example.reading, !reading.isEmpty {
                                Text(reading)
                                    .font(.subheadline.monospaced())
                                    .foregroundStyle(.blue)
                            }
                            if showTranslations {
                                Text(example.translationJa)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            if let plan = lesson.learningPlan, !plan.introducedForms.isEmpty {
                Section("読解のための語形") {
                    Text("意味が分かる語だけを既知として登録してください。語形の登録は保存され、同期を有効にすると他の端末にも反映されます。")
                        .font(.caption).foregroundStyle(.secondary)
                    Toggle("既知の語形も表示", isOn: $showKnownForms)
                    ForEach(plan.introducedForms.filter { showKnownForms || !knownForms.contains($0.key) }) { form in
                        formRow(form)
                    }
                }
            }

            if let plan = lesson.learningPlan {
                ForEach(Array(plan.readings.enumerated()), id: \.element.id) { index, reading in
                    readingSection(reading, number: index + 1)
                }
            }

            if !lesson.targetVocab.isEmpty || !(lesson.learningPlan?.introducedForms ?? []).isEmpty {
                Section("単語の予習・復習") {
                    NavigationLink {
                        LessonVocabularyView(lesson: lesson)
                    } label: {
                        Label("この課の単語を学習", systemImage: "text.book.closed")
                    }
                }
            }

            if !lesson.targetVocab.isEmpty {
                Section("語彙") {
                    ForEach(lesson.targetVocab) { vocabulary in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(alignment: .firstTextBaseline) {
                                Text(vocabulary.term)
                                    .font(.headline)
                                if let reading = vocabulary.reading, !reading.isEmpty {
                                    Text(reading)
                                        .font(.subheadline.monospaced())
                                        .foregroundStyle(.blue)
                                }
                            }
                            Text(vocabulary.meaningJa)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(vocabulary.example)
                                    Spacer()
                                    SpeechButton(text: vocabulary.example, language: lesson.language)
                                }
                                if let exampleReading = vocabulary.exampleReading, !exampleReading.isEmpty {
                                    Text(exampleReading)
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.blue)
                                }
                                Text(vocabulary.exampleTranslationJa)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }

            if let plan = lesson.learningPlan, let lexemes = plan.lexemes, !lexemes.isEmpty {
                Section("語彙の語形・語義") {
                    ForEach(lexemes) { lexeme in
                        DisclosureGroup("\(lexeme.lemma) — \(lexeme.meaningJa)") {
                            ForEach(lexeme.forms) { form in
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(form.display).font(.headline)
                                        Text(form.features).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Button {
                                        store.toggleKnownForm(form.key, language: lesson.language)
                                    } label: {
                                        Label(knownForms.contains(form.key) ? "既知" : "未登録",
                                              systemImage: knownForms.contains(form.key) ? "checkmark.circle.fill" : "circle")
                                    }
                                    .buttonStyle(.borderless)
                                }
                            }
                        }
                    }
                }
            }

            if let concepts = lesson.learningPlan?.grammarConcepts, !concepts.isEmpty {
                Section("文法項目の前提・正答状況") {
                    ForEach(concepts) { concept in
                        let relevant = lesson.exercises.filter { $0.grammarIDs?.contains(concept.id) == true }
                        let correct = store.progressByLessonID[lesson.id]?.correctExerciseIDs ?? []
                        VStack(alignment: .leading, spacing: 4) {
                            Text(concept.titleJa)
                            Text("関連問題の正答 \(relevant.filter { correct.contains($0.id) }.count)/\(relevant.count)")
                                .font(.caption).foregroundStyle(.secondary)
                            if concept.dependencyStatus == "explicit" || concept.dependencyStatus == "editorial_draft" {
                                let allConcepts = store.courses.flatMap(\.units).flatMap(\.lessons)
                                    .flatMap { $0.learningPlan?.grammarConcepts ?? [] }
                                let titles = concept.prerequisiteIds.compactMap { id in allConcepts.first { $0.id == id }?.titleJa }
                                Text("\(concept.dependencyStatus == "editorial_draft" ? "前提候補（編集草稿）" : "前提"): \(titles.joined(separator: " / "))")
                                    .font(.caption).foregroundStyle(.secondary)
                                if let reason = concept.dependencyReasonJa {
                                    Text(reason).font(.caption).foregroundStyle(.secondary)
                                }
                            } else {
                                Text("前提は旧教材の課単位で管理").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            if !lesson.targetGrammar.isEmpty {
                Section("文法項目") {
                    ForEach(lesson.targetGrammar, id: \.self) { grammar in
                        Text(grammar)
                    }
                }
            }

            Section("記述練習・復習") {
                ForEach(lesson.exercises) { exercise in
                    if let exerciseRow {
                        exerciseRow(exercise)
                    } else {
                        NavigationLink(exercise.promptJa, value: exercise.id)
                    }
                }
            }

            if let nextLessonTitle, let goToNextLesson {
                Section {
                    Button {
                        goToNextLesson()
                    } label: {
                        Label("次のLesson: \(nextLessonTitle)", systemImage: "arrow.right.circle")
                    }
                }
            }
        }
        .navigationTitle(lesson.titleJa)
    }
}

struct SpeechButton: View {
    var text: String
    var language: Language
    @StateObject private var speaker = ExampleSpeechSynthesizer()

    var body: some View {
        if AVSpeechSynthesisVoice(language: language.speechVoiceIdentifier)?.language != language.speechVoiceIdentifier {
            Text("音声未対応").font(.caption).foregroundStyle(.secondary)
                .accessibilityLabel("この言語の読み上げ音声がありません")
        } else {
        Button {
            speaker.speak(text, language: language)
        } label: {
            Image(systemName: speaker.isSpeaking ? "speaker.wave.2.fill" : "speaker.wave.2")
                .imageScale(.medium)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("例文を読み上げ")
        .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }
}

@MainActor
private final class ExampleSpeechSynthesizer: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published var isSpeaking = false

    private let synthesizer = AVSpeechSynthesizer()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func speak(_ text: String, language: Language) {
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedText.isEmpty else { return }

        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }

        let utterance = AVSpeechUtterance(string: trimmedText)
        guard let voice = AVSpeechSynthesisVoice(language: language.speechVoiceIdentifier),
              voice.language == language.speechVoiceIdentifier else { return }
        utterance.voice = voice
        utterance.rate = language == .cantonese ? 0.42 : 0.46
        utterance.pitchMultiplier = 1.0
        synthesizer.speak(utterance)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        Task { @MainActor in isSpeaking = true }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in isSpeaking = false }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in isSpeaking = false }
    }
}

private extension Language {
    var speechVoiceIdentifier: String {
        switch self {
        case .cantonese:
            "zh-HK"
        case .german:
            "de-DE"
        case .korean:
            "ko-KR"
        case .swedish:
            "sv-SE"
        case .finnish:
            "fi-FI"
        case .english:
            "en-US"
        case .japanese:
            "ja-JP"
        }
    }
}
