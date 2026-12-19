import SwiftUI

@main
struct WanderCraftApp: App {
    @State private var store = TravelStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .onOpenURL { url in
                    store.handleIncomingURL(url)
                }
        }
    }
}
