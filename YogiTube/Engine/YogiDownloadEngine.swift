import Foundation
import Photos
import Combine

@MainActor
final class YogiDownloadEngine: NSObject, ObservableObject {
    @Published var activeDownload: DownloadItem?
    @Published var history: [HistoryItem] = []

    private let historyKey = "yogitube_ios_history_v1"
    private var currentTask: URLSessionDownloadTask?
    private var progressObservation: NSKeyValueObservation?

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.default
        config.httpMaximumConnectionsPerHost = 6
        config.timeoutIntervalForRequest = 30
        return URLSession(configuration: config)
    }()

    override init() {
        super.init()
        loadHistory()
        warmUpConnections()
    }

    func warmUpConnections() {
        let urls = [
            "https://m.youtube.com/favicon.ico",
            "https://i.ytimg.com/generate_204"
        ]
        for u in urls {
            guard let url = URL(string: u) else { continue }
            var req = URLRequest(url: url)
            req.httpMethod = "HEAD"
            session.dataTask(with: req).resume()
        }
    }

    // MARK: - URL Detection
    static func extractYouTubeVideoId(_ input: String) -> String? {
        let pattern = "(?:v=|/v/|youtu\\.be/|/embed/|/shorts/|/live/|&v=)([a-zA-Z0-9_-]{11})"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(input.startIndex..., in: input)
        if let match = regex.firstMatch(in: input, range: range),
           let idRange = Range(match.range(at: 1), in: input) {
            return String(input[idRange])
        }
        return nil
    }

    static func isInstagramOrFacebookURL(_ input: String) -> Bool {
        let lower = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return lower.contains("instagram.com/") ||
            lower.contains("instagr.am/") ||
            lower.contains("facebook.com/") ||
            lower.contains("fb.watch/") ||
            lower.contains("fb.com/")
    }

    static func isSupportedURL(_ input: String) -> Bool {
        extractYouTubeVideoId(input) != nil || isInstagramOrFacebookURL(input)
    }

    // MARK: - Fetch Video Info
    func fetchVideoDetails(for rawURL: String) async throws -> VideoInfo {
        let cleanURL = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let qualities = [
            QualityOption(id: "1080", label: "1080p Full HD", subtitle: "Full HD (1920x1080) • MP4", isAudioOnly: false),
            QualityOption(id: "720", label: "720p HD", subtitle: "Crisp HD (1280x720) • MP4", isAudioOnly: false),
            QualityOption(id: "480", label: "480p SD", subtitle: "Standard (854x480) • MP4", isAudioOnly: false),
            QualityOption(id: "360", label: "360p Fast", subtitle: "Data Saver • Fast", isAudioOnly: false),
            QualityOption(id: "audio", label: "MP3 Audio Only", subtitle: "High Quality Audio", isAudioOnly: true)
        ]

        if let vid = Self.extractYouTubeVideoId(cleanURL) {
            var title = "YogiTube Video (\(vid))"
            var author = "Creator"
            let thumb = "https://img.youtube.com/vi/\(vid)/hqdefault.jpg"
            if let oembedURL = URL(string: "https://www.youtube.com/oembed?url=https://www.youtube.com/watch?v=\(vid)&format=json") {
                if let (data, _) = try? await session.data(from: oembedURL),
                   let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    title = (json["title"] as? String) ?? title
                    author = (json["author_name"] as? String) ?? author
                }
            }
            return VideoInfo(
                id: vid,
                sourceURL: "https://www.youtube.com/watch?v=\(vid)",
                title: title,
                author: author,
                durationText: "Ready to download",
                thumbnailURL: thumb,
                qualities: qualities
            )
        } else if Self.isInstagramOrFacebookURL(cleanURL) {
            let isInsta = cleanURL.lowercased().contains("insta")
            return VideoInfo(
                id: cleanURL,
                sourceURL: cleanURL,
                title: isInsta ? "Instagram Reel / Video" : "Facebook Reel / Video",
                author: isInsta ? "Instagram" : "Facebook",
                durationText: "Ready to download",
                thumbnailURL: "",
                qualities: qualities
            )
        } else {
            throw NSError(domain: "YogiTube", code: 400, userInfo: [NSLocalizedDescriptionKey: "Unsupported URL. Paste a YouTube, Instagram, or Facebook link."])
        }
    }

    // MARK: - Direct Stream Resolution + Download
    func startDownload(sourceURL: String, title: String, quality: QualityOption) {
        let taskId = UUID().uuidString
        activeDownload = DownloadItem(
            id: taskId,
            title: title,
            qualityLabel: quality.label,
            progress: 0.05,
            speedText: "Resolving stream...",
            status: .downloading
        )

        Task {
            do {
                let directURL = try await resolveStreamURL(sourceURL: sourceURL, quality: quality)
                try await downloadFile(from: directURL, taskId: taskId, title: title, quality: quality)
            } catch {
                activeDownload = DownloadItem(
                    id: taskId,
                    title: title,
                    qualityLabel: quality.label,
                    progress: 0,
                    speedText: error.localizedDescription,
                    status: .failed
                )
            }
        }
    }

    private func resolveStreamURL(sourceURL: String, quality: QualityOption) async throws -> URL {
        // Uses Cobalt-compatible public resolver API for iOS (where yt-dlp Python runtime is unavailable)
        guard let apiURL = URL(string: "https://api.cobalt.tools/") else {
            throw NSError(domain: "YogiTube", code: 500, userInfo: [NSLocalizedDescriptionKey: "Invalid resolver endpoint"])
        }
        var req = URLRequest(url: apiURL)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "url": sourceURL,
            "videoQuality": quality.isAudioOnly ? "720" : quality.id,
            "downloadMode": quality.isAudioOnly ? "audio" : "auto",
            "audioFormat": "mp3"
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let urlStr = json["url"] as? String,
              let resolved = URL(string: urlStr) else {
            throw NSError(domain: "YogiTube", code: 502, userInfo: [NSLocalizedDescriptionKey: "Stream resolver unavailable. Try again."])
        }
        return resolved
    }

    private func downloadFile(from url: URL, taskId: String, title: String, quality: QualityOption) async throws {
        let ext = quality.isAudioOnly ? "mp3" : "mp4"
        let safeTitle = title
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .prefix(8)
            .joined(separator: "_")
        let fileName = "\(safeTitle.isEmpty ? "YogiTube" : safeTitle)_\(Int(Date().timeIntervalSince1970)).\(ext)"

        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let folder = docs.appendingPathComponent("YogiDownloads")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let destURL = folder.appendingPathComponent(fileName)

        let tempURL: URL = try await withCheckedThrowingContinuation { continuation in
            let task = session.downloadTask(with: url) { localURL, _, error in
                if let error = error {
                    continuation.resume(throwing: error)
                } else if let localURL = localURL {
                    continuation.resume(returning: localURL)
                } else {
                    continuation.resume(throwing: NSError(domain: "YogiTube", code: 500, userInfo: [NSLocalizedDescriptionKey: "Empty download"]))
                }
            }
            self.currentTask = task
            self.progressObservation = task.progress.observe(\.fractionCompleted) { [weak self] prog, _ in
                Task { @MainActor in
                    self?.activeDownload?.progress = max(0.05, prog.fractionCompleted)
                    self?.activeDownload?.speedText = "\(Int(prog.fractionCompleted * 100))%"
                }
            }
            task.resume()
        }

        progressObservation?.invalidate()
        progressObservation = nil
        if FileManager.default.fileExists(atPath: destURL.path) {
            try FileManager.default.removeItem(at: destURL)
        }
        try FileManager.default.moveItem(at: tempURL, to: destURL)

        if !quality.isAudioOnly {
            saveVideoToPhotosIfAuthorized(fileURL: destURL)
        }

        let attrs = try? FileManager.default.attributesOfItem(atPath: destURL.path)
        let bytes = (attrs?[.size] as? Int64) ?? 0
        let sizeMB = Double(bytes) / (1024.0 * 1024.0)
        let sizeText = String(format: "%.1f MB", sizeMB)

        let df = DateFormatter()
        df.dateStyle = .medium
        let item = HistoryItem(
            id: taskId,
            title: title,
            quality: quality.label,
            sizeText: sizeText,
            dateText: df.string(from: Date()),
            fileName: fileName,
            isAudio: quality.isAudioOnly
        )
        history.insert(item, at: 0)
        saveHistory()
        activeDownload = nil
    }

    private func saveVideoToPhotosIfAuthorized(fileURL: URL) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else { return }
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: fileURL)
            })
        }
    }

    // MARK: - Library Management
    func deleteItem(_ item: HistoryItem) {
        try? FileManager.default.removeItem(at: item.fileURL)
        history.removeAll { $0.id == item.id }
        saveHistory()
    }

    func clearAll() {
        for item in history {
            try? FileManager.default.removeItem(at: item.fileURL)
        }
        history.removeAll()
        saveHistory()
    }

    var totalStorageText: String {
        let totalBytes = history.reduce(Int64(0)) { acc, item in
            let attrs = try? FileManager.default.attributesOfItem(atPath: item.fileURL.path)
            return acc + ((attrs?[.size] as? Int64) ?? 0)
        }
        let mb = Double(totalBytes) / (1024.0 * 1024.0)
        if mb >= 1024.0 {
            return String(format: "\(history.count) files • %.2f GB", mb / 1024.0)
        } else {
            return String(format: "\(history.count) files • %.1f MB", mb)
        }
    }

    private func loadHistory() {
        guard let data = UserDefaults.standard.data(forKey: historyKey),
              let decoded = try? JSONDecoder().decode([HistoryItem].self, from: data) else { return }
        history = decoded
    }

    private func saveHistory() {
        if let data = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(data, forKey: historyKey)
        }
    }
}
