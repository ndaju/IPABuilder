import SwiftUI

@main
struct IPABuilderApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var viewModel = BuildViewModel.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(viewModel)
        }
        .windowResizability(.contentMinSize)
    }
}
