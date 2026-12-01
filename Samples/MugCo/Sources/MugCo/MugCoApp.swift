import SwiftUI

@main
struct MugCoApp: App {
    var body: some Scene {
        Window("Mug Co. Support", id: "main") {
            InboxView()
                .frame(width: 960, height: 600)
        }
        .windowResizability(.contentSize)
    }
}
