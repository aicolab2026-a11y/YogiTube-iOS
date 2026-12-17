import SwiftUI

struct ContentView: View {
    @ObservedObject var settingsStore: YogiSettingsStore
    @ObservedObject var downloadEngine: YogiDownloadEngine

    @State private var selectedTab: Int = 0
    @State private var downloaderInitialURL: String = ""

    private var theme: YogiThemePreset { settingsStore.settings.themePreset }

    var body: some View {
        TabView(selection: $selectedTab) {
            WatchView(
                settingsStore: settingsStore,
                downloadEngine: downloadEngine,
                onOpenInDownloader: { url in
                    downloaderInitialURL = url
                    selectedTab = 1
                }
            )
            .tabItem {
                Label("Watch", systemImage: "play.rectangle.fill")
            }
            .tag(0)

            DownloadView(
                settingsStore: settingsStore,
                downloadEngine: downloadEngine,
                initialURL: $downloaderInitialURL
            )
            .tabItem {
                Label("Download", systemImage: "arrow.down.circle.fill")
            }
            .tag(1)

            LibraryView(
                settingsStore: settingsStore,
                downloadEngine: downloadEngine
            )
            .tabItem {
                Label("Library", systemImage: "folder.fill")
            }
            .tag(2)

            SettingsView(settingsStore: settingsStore)
            .tabItem {
                Label("Settings", systemImage: "gearshape.fill")
            }
            .tag(3)
        }
        .tint(theme.primary)
        .preferredColorScheme(theme.isLight ? .light : .dark)
        .onOpenURL { url in
            let str = url.absoluteString
            if YogiDownloadEngine.isSupportedURL(str) {
                downloaderInitialURL = str
                selectedTab = 1
            }
        }
    }
}
