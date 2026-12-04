import SwiftUI

public struct TodayView: View {
    @EnvironmentObject private var store: AppStore
    @State private var selectedLanguage: Language = .german

    public init() {}

    private var course: Course? { store.courses.first { $0.language == selectedLanguage } }
    private var lessons: [Lesson] { course?.units.flatMap(\.lessons) ?? [] }
    private var next: Lesson? {
        lessons.first { store.progressService.correctCount(lesson: $0, progress: store.progressByLessonID[$0.id]) < $0.exercises.count }
    }
    private var reviews: [Card] { store.dueCards.filter { $0.language == selectedLanguage } }

    public var body: some View {
        NavigationStack {
            List {
                if let error = store.contentLoadError {
                    Section("教材エラー") { Text(error).foregroundStyle(.red) }
                }
                Picker("学習言語", selection: $selectedLanguage) {
                    ForEach(store.courses.map(\.language)) { language in
                        Text(language.displayNameJa).tag(language)
                    }
                }
                Section("今日の復習") {
                    Label("\(reviews.count)枚の期限到来カード", systemImage: "rectangle.stack.badge.play")
                    let weak = lessons.filter { lesson in
                        let progress = store.progressByLessonID[lesson.id]
                        return (progress?.completedExerciseIDs.count ?? 0) > store.progressService.correctCount(lesson: lesson, progress: progress)
                    }
                    ForEach(weak.prefix(3)) { lesson in
                        if let question = lesson.exercises.first(where: {
                            let progress = store.progressByLessonID[lesson.id]
                            return progress?.completedExerciseIDs.contains($0.id) == true && progress?.correctExerciseIDs.contains($0.id) != true
                        }) {
                            NavigationLink {
                                ExerciseView(lesson: lesson, exercise: question)
                            } label: {
                                VStack(alignment: .leading) {
                                    Text("要復習：\(lesson.titleJa)")
                                    Text(question.promptJa).font(.caption).lineLimit(2)
                                }
                            }
                        }
                    }
                }
                Section("単語学習") {
                    NavigationLink {
                        VocabularyView(initialLanguage: selectedLanguage, embedded: true)
                    } label: {
                        Label("基本語彙・レッスンの予習", systemImage: "text.book.closed")
                    }
                }
                Section("次のレッスン") {
                    if let lesson = next {
                        NavigationLink {
                            LessonDetailView(lesson: lesson, exerciseRow: { exercise in
                                AnyView(NavigationLink {
                                    ExerciseView(lesson: lesson, exercise: exercise)
                                } label: { Text(exercise.promptJa) })
                            })
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("\(lesson.level.displayName) · \(lesson.titleJa)").font(.headline)
                                Text(lesson.goalJa).font(.subheadline)
                                let correct = store.progressService.correctCount(lesson: lesson, progress: store.progressByLessonID[lesson.id])
                                ProgressView(value: Double(correct), total: Double(max(1, lesson.exercises.count)))
                                Text("正答 \(correct)/\(lesson.exercises.count) 問").font(.caption)
                            }
                        }
                    } else if !lessons.isEmpty {
                        Text("現行の課題はすべて正答済みです。長期定着のため復習を続けましょう。")
                    }
                }
                Section("次の読解候補") {
                    if let reader = lessons.first(where: { lesson in
                        guard let plan = lesson.learningPlan, !plan.readings.isEmpty else { return false }
                        return plan.prerequisiteLessonIds.allSatisfy { store.progressByLessonID[$0]?.isCompleted == true }
                            && store.progressByLessonID[lesson.id]?.isCompleted != true
                    }), let reading = reader.learningPlan?.readings.first {
                        NavigationLink {
                            LessonDetailView(lesson: reader, exerciseRow: { exercise in
                                AnyView(NavigationLink { ExerciseView(lesson: reader, exercise: exercise) } label: { Text(exercise.promptJa) })
                            })
                        } label: {
                            VStack(alignment: .leading) {
                                Text(reader.titleJa)
                                Text("自己申告既知率 \(reading.coverage(knownForms: store.knownForms(for: selectedLanguage)).formatted(.percent.precision(.fractionLength(0))))").font(.caption)
                            }
                        }
                    } else {
                        Text("先行課を学習すると読解候補が表示されます。").font(.caption)
                    }
                }
            }
            .navigationTitle("今日の学習")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    NavigationLink {
                        SettingsView()
                    } label: { Label("設定", systemImage: "gearshape") }
                }
            }
        }
    }
}
