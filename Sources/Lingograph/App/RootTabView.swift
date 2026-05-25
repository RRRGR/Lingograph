import SwiftUI

public struct RootTabView: View {
    public init() {}

    public var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("Today", systemImage: "sun.max") }
            LessonsView()
                .tabItem { Label("Lessons", systemImage: "book") }
            ReviewView()
                .tabItem { Label("Review", systemImage: "rectangle.stack") }
            ChatView()
                .tabItem { Label("Chat", systemImage: "message") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
    }
}
