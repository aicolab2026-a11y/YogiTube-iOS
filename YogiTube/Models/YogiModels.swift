import Foundation
import Combine

struct YogiSettings: Codable {
    var themePreset: YogiThemePreset = .neonCyber
    var sponsorBlockEnabled: Bool = true
    var hideShorts: Bool = false
    var hideComments: Bool = false
    var backgroundPlayEnabled: Bool = true
    var pipOnLeaveEnabled: Bool = true
    var turboDownload: Bool = true
}

final class YogiSettingsStore: ObservableObject {
    @Published var settings: YogiSettings {
        didSet { save() }
    }

    private let key = "yogitube_ios_settings_v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode(YogiSettings.self, from: data) {
            self.settings = decoded
        } else {
            self.settings = YogiSettings()
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

enum DownloadStatus: String, Codable {
    case queued
    case downloading
    case completed
    case failed
}

struct QualityOption: Identifiable, Hashable {
    let id: String
    let label: String
    let subtitle: String
    let isAudioOnly: Bool
}

struct VideoInfo: Identifiable {
    let id: String
    let sourceURL: String
    let title: String
    let author: String
    let durationText: String
    let thumbnailURL: String
    let qualities: [QualityOption]
}

struct DownloadItem: Identifiable {
    let id: String
    let title: String
    let qualityLabel: String
    var progress: Double
    var speedText: String
    var status: DownloadStatus
}

struct HistoryItem: Identifiable, Codable, Equatable {
    let id: String
    let title: String
    let quality: String
    let sizeText: String
    let dateText: String
    let fileName: String
    let isAudio: Bool

    var fileURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("YogiDownloads").appendingPathComponent(fileName)
    }
}
