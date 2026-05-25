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

                Section("進行中のレッスン") {
                    ForEach(store.courses.flatMap(\.units).flatMap(\.lessons)) { lesson in
                        let progress = store.progressByLessonID[lesson.id]
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(lesson.titleJa)
                                    .font(.headline)
                                Text(lesson.goalJa)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(progress?.isCompleted == true ? "完了" : "未完了")
                                .font(.caption)
                                .foregroundStyle(progress?.isCompleted == true ? .green : .secondary)
                        }
                    }
                }
            }
            .navigationTitle("Today")
        }
    }
}
