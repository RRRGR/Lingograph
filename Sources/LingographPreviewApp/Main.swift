import SwiftUI
import Lingograph

@main
struct LingographPreviewApp: App {
    @StateObject private var store = AppStore.preview

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(store)
        }
    }
}
