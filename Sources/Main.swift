import SwiftUI
import AppKit

@main
struct MapFlightApp: App {
    var body: some Scene {
        WindowGroup {
            ControlPanel()
                .frame(minWidth: 1040, minHeight: 700)
                .onAppear {
                    // Tailor the window look on appearance
                    if let window = NSApplication.shared.windows.first {
                        window.title = "MapFlight"
                        window.subtitle = "3D Flyover Presentation Overlay"
                        window.titlebarAppearsTransparent = true
                        window.titleVisibility = .visible
                        window.styleMask.insert(.fullSizeContentView)
                        
                        // Set dark mode appearance
                        window.appearance = NSAppearance(named: .darkAqua)
                    }
                }
        }
        .windowStyle(.hiddenTitleBar)
    }
}
