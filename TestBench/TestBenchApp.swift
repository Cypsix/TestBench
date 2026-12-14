import SwiftUI

@main
struct TestBenchApp: App {
    init() {
        // Create these right away so iOS can hand us call/notification
        // events even when the app was started by one of them.
        _ = CallManager.shared
        _ = MessageManager.shared
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

struct RootView: View {
    var body: some View {
        TabView {
            CallsView()
                .tabItem { Label("Calls", systemImage: "phone.fill") }
            MessagesView()
                .tabItem { Label("Messages", systemImage: "message.fill") }
            LogView()
                .tabItem { Label("Log", systemImage: "list.bullet.rectangle") }
        }
        .onAppear { MessageManager.shared.requestPermission() }
    }
}
