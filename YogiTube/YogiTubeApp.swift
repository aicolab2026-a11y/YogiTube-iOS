import SwiftUI
import AVFoundation

@main
struct YogiTubeApp: App {
    @StateObject private var settingsStore = YogiSettingsStore()
    @StateObject private var downloadEngine = YogiDownloadEngine()

    init() {
        configureBackgroundAudioSession()
    }

    var body: some Scene {
        WindowGroup {
            ContentView(
                settingsStore: settingsStore,
                downloadEngine: downloadEngine
            )
        }
    }

    private func configureBackgroundAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .moviePlayback, options: [])
        try? session.setActive(true)
    }
}
