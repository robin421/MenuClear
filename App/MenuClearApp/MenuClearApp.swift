import SwiftUI
import MenuClearCore

@main
struct MenuClearApplication: App {
    var body: some Scene {
        Settings {
            Text("MenuClear \(MenuClearCoreVersion.current)")
                .padding()
        }
    }
}
