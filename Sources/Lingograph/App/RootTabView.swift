import SwiftUI

public struct RootTabView: View {
    public init() {}

    public var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("Today", systemImage: "sun.max") }
            LessonsView()
                .tabItem { Label("Lessons", systemImage: "book") }
            VocabularyView()
                .tabItem { Label("Vocab", systemImage: "text.book.closed") }
            ReviewView()
                .tabItem { Label("Review", systemImage: "rectangle.stack") }
            ChatView()
                .tabItem { Label("Chat", systemImage: "message") }
        }
    }
}
