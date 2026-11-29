import Cocoa

/// The entry point. Deliberately not a SwiftUI `App`.
///
/// A SwiftUI `App` must vend at least one scene, and on macOS 26 and later a
/// `Settings { EmptyView() }` placeholder opens as a blank window at launch.
/// The main window is a plain `NSWindow` from the app delegate, and the menu
/// bar is built there.
///
/// `@main` on a type rather than top-level code in a `main.swift`, because
/// `AppDelegate` is `@MainActor` and top-level code is not isolated to it.
@main
enum GlypharyMain {

    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}
