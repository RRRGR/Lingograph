import SwiftUI

@main
struct LingographIOSApp: App {
    @StateObject private var store = AppStore.live()

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(store)
                .task {
                    await store.synchronizeIfEnabled()
                }
        }
    }
}
