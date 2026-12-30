import SwiftUI

@main
struct ReadifyApp: App {
    @StateObject private var store = BookStore()
    @StateObject private var settings = AppSettings()
    @StateObject private var speaker = SpeakerCoordinator()

    var body: some Scene {
        WindowGroup {
            LibraryView()
                .environmentObject(store)
                .environmentObject(settings)
                .environmentObject(speaker)
        }
    }
}
