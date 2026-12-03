import SwiftUI

public struct TodayView: View {
    @EnvironmentObject private var store: AppStore

    public init() {}

    public var body: some View {
        NavigationStack {
            List {
                Section("今日の復習") {
                    Label("\(store.dueCards.count)枚のカード", systemImage: "rectangle.stack.badge.play")
                }

                Section("各言語の次のレッスン") {
                    ForEach(store.courses.compactMap { course in
                        course.units.flatMap(\.lessons).first { lesson in
                            let answered = store.progressByLessonID[lesson.id]?.completedExerciseIDs ?? []
                            return !Set(lesson.exercises.map(\.id)).isSubset(of: answered)
                        }
                    }) { lesson in
                        let answered = store.progressByLessonID[lesson.id]?.completedExerciseIDs ?? []
                        let answeredCount = lesson.exercises.filter { answered.contains($0.id) }.count
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(lesson.language.displayNameJa) · \(lesson.level.displayName)")
                                    .font(.caption).foregroundStyle(.secondary)
                                Text(lesson.titleJa)
                                    .font(.headline)
                                Text(lesson.goalJa)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(answeredCount)/\(lesson.exercises.count) 問")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Today")
        }
    }
}
