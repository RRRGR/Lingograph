import SwiftUI

public struct LingographApp: App {
    @StateObject private var store = AppStore.live()

    public init() {}

    public var body: some Scene {
        WindowGroup {
            RootTabView()
                .environmentObject(store)
                .task {
                    await store.synchronizeIfEnabled()
                }
        }
    }
}
