import SwiftUI

@main
struct SpeakerCleanseApp: App {
    @StateObject private var engine = AudioCleanerEngine()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(engine)
                .preferredColorScheme(.dark)
        }
    }
}
