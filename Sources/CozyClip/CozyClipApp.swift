import SwiftUI

@main
struct CozyClipApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .preferredColorScheme(.light)
                .onOpenURL { url in
                    if url.isFileURL {
                        model.loadLocalPreview(url)
                    } else {
                        model.urlText = url.absoluteString
                        model.fetch()
                    }
                }
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultSize(width: CozyTheme.emptySize.width, height: CozyTheme.emptySize.height)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}
