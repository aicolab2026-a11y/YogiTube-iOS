import SwiftUI

struct DownloadView: View {
    @ObservedObject var settingsStore: YogiSettingsStore
    @ObservedObject var downloadEngine: YogiDownloadEngine
    @Binding var initialURL: String

    @State private var urlText: String = ""
    @State private var detectedClipboardURL: String? = nil
    @State private var isLoadingInfo: Bool = false
    @State private var videoInfo: VideoInfo? = nil
    @State private var errorMessage: String? = nil

    private var theme: YogiThemePreset { settingsStore.settings.themePreset }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                // Clipboard Auto-Detect Pill
                if let clipURL = detectedClipboardURL {
                    Button {
                        urlText = clipURL
                        detectedClipboardURL = nil
                        fetchInfo(clipURL)
                    } label: {
                        HStack {
                            Image(systemName: "link")
                                .foregroundColor(theme.primary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Link detected in clipboard")
                                    .font(.caption.bold())
                                    .foregroundColor(.white)
                                Text("Tap to paste & fetch")
                                    .font(.caption2)
                                    .foregroundColor(theme.primary)
                            }
                            Spacer()
                            Button {
                                detectedClipboardURL = nil
                            } label: {
                                Image(systemName: "xmark")
                                    .foregroundColor(.gray)
                            }
                        }
                        .padding(12)
                        .background(theme.primary.opacity(0.14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(theme.primary.opacity(0.45), lineWidth: 1))
                        .cornerRadius(14)
                    }
                    .buttonStyle(.plain)
                }

                // URL Input Card
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("PASTE YOUTUBE / INSTAGRAM / FACEBOOK LINK")
                            .font(.caption.bold())
                            .foregroundColor(.white)
                        Spacer()
                        Text("MP4 • REEL • MP3")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(Color(hex: 0x4ADE80))
                    }

                    HStack {
                        TextField("YouTube, Instagram Reel, or Facebook URL", text: $urlText)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .foregroundColor(.white)
                            .onSubmit { fetchInfo(urlText) }

                        if !urlText.isEmpty {
                            Button {
                                urlText = ""
                                videoInfo = nil
                                errorMessage = nil
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.gray)
                            }
                        }
                    }
                    .padding(12)
                    .background(Color.black.opacity(0.25))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.primary.opacity(0.5), lineWidth: 1))
                    .cornerRadius(12)

                    HStack(spacing: 10) {
                        Button {
                            if let clip = UIPasteboard.general.string {
                                urlText = clip
                                fetchInfo(clip)
                            }
                        } label: {
                            Label("Paste", systemImage: "doc.on.clipboard")
                                .font(.subheadline.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(Color.white.opacity(0.08))
                                .foregroundColor(.white)
                                .cornerRadius(12)
                        }

                        Button {
                            fetchInfo(urlText)
                        } label: {
                            Label("Fetch", systemImage: "magnifyingglass")
                                .font(.subheadline.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(LinearGradient(colors: [theme.primary, theme.secondary], startPoint: .leading, endPoint: .trailing))
                                .foregroundColor(.white)
                                .cornerRadius(12)
                        }
                    }
                }
                .padding(14)
                .background(theme.surface)
                .cornerRadius(16)

                // Active Download Status
                if let active = downloadEngine.activeDownload {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(active.title)
                                .font(.subheadline.bold())
                                .foregroundColor(.white)
                                .lineLimit(1)
                            Spacer()
                            Text(active.speedText)
                                .font(.caption.bold())
                                .foregroundColor(active.status == .failed ? .red : Color(hex: 0x4ADE80))
                        }
                        if active.status == .downloading {
                            ProgressView(value: active.progress)
                                .tint(theme.primary)
                        }
                    }
                    .padding(14)
                    .background(theme.surface)
                    .cornerRadius(14)
                }

                // Shimmer Loading Card
                if isLoadingInfo {
                    VStack(alignment: .leading, spacing: 10) {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.white.opacity(0.08))
                            .frame(height: 180)
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.white.opacity(0.08))
                            .frame(height: 16)
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.white.opacity(0.08))
                            .frame(width: 180, height: 12)
                    }
                    .padding(14)
                    .background(theme.surface)
                    .cornerRadius(16)
                }

                if let err = errorMessage {
                    Text(err)
                        .font(.caption)
                        .foregroundColor(.red)
                }

                // Video Info & Qualities
                if let info = videoInfo {
                    VStack(alignment: .leading, spacing: 12) {
                        if let thumbURL = URL(string: info.thumbnailURL), !info.thumbnailURL.isEmpty {
                            AsyncImage(url: thumbURL) { image in
                                image.resizable().scaledToFill()
                            } placeholder: {
                                Color.black.opacity(0.3)
                            }
                            .frame(height: 185)
                            .clipped()
                            .cornerRadius(12)
                        }

                        Text(info.title)
                            .font(.headline)
                            .foregroundColor(.white)
                        Text("\(info.author) • \(info.durationText)")
                            .font(.caption)
                            .foregroundColor(.gray)

                        ForEach(info.qualities) { q in
                            Button {
                                downloadEngine.startDownload(sourceURL: info.sourceURL, title: info.title, quality: q)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(q.label)
                                            .font(.subheadline.bold())
                                            .foregroundColor(.white)
                                        Text(q.subtitle)
                                            .font(.caption2)
                                            .foregroundColor(.gray)
                                    }
                                    Spacer()
                                    Image(systemName: "arrow.down.circle.fill")
                                        .font(.title3)
                                        .foregroundColor(theme.primary)
                                }
                                .padding(12)
                                .background(Color.white.opacity(0.06))
                                .cornerRadius(12)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(14)
                    .background(theme.surface)
                    .cornerRadius(16)
                }
            }
            .padding(16)
        }
        .background(theme.background.ignoresSafeArea())
        .onAppear {
            if !initialURL.isEmpty {
                urlText = initialURL
                initialURL = ""
                fetchInfo(urlText)
            } else if let clip = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !clip.isEmpty, clip != urlText, YogiDownloadEngine.isSupportedURL(clip) {
                detectedClipboardURL = clip
            }
        }
    }

    private func fetchInfo(_ input: String) {
        guard !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        isLoadingInfo = true
        errorMessage = nil
        Task {
            do {
                let info = try await downloadEngine.fetchVideoDetails(for: input)
                videoInfo = info
            } catch {
                errorMessage = error.localizedDescription
            }
            isLoadingInfo = false
        }
    }
}
