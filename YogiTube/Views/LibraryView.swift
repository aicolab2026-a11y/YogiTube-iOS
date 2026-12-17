import SwiftUI
import AVKit

struct LibraryView: View {
    @ObservedObject var settingsStore: YogiSettingsStore
    @ObservedObject var downloadEngine: YogiDownloadEngine

    @State private var searchQuery: String = ""
    @State private var selectedFilter: String = "ALL"
    @State private var playingItem: HistoryItem? = nil
    @State private var shareURL: URL? = nil

    private var theme: YogiThemePreset { settingsStore.settings.themePreset }

    private var filteredItems: [HistoryItem] {
        downloadEngine.history.filter { item in
            let matchesFilter = selectedFilter == "ALL" ||
                (selectedFilter == "VIDEO" && !item.isAudio) ||
                (selectedFilter == "AUDIO" && item.isAudio)
            let matchesQuery = searchQuery.isEmpty || item.title.localizedCaseInsensitiveContains(searchQuery)
            return matchesFilter && matchesQuery
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Library")
                        .font(.title3.bold())
                        .foregroundColor(.white)
                    Text(downloadEngine.totalStorageText)
                        .font(.caption)
                        .foregroundColor(.gray)
                }
                Spacer()
                if !downloadEngine.history.isEmpty {
                    Button("Clear All") {
                        downloadEngine.clearAll()
                    }
                    .font(.caption.bold())
                    .foregroundColor(.red)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)

            if !downloadEngine.history.isEmpty {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundColor(.gray)
                    TextField("Search downloads...", text: $searchQuery)
                        .foregroundColor(.white)
                }
                .padding(10)
                .background(theme.surface)
                .cornerRadius(12)
                .padding(.horizontal, 16)

                HStack(spacing: 8) {
                    FilterPill(title: "All (\(downloadEngine.history.count))", isSelected: selectedFilter == "ALL", theme: theme) {
                        selectedFilter = "ALL"
                    }
                    FilterPill(title: "Videos", isSelected: selectedFilter == "VIDEO", theme: theme) {
                        selectedFilter = "VIDEO"
                    }
                    FilterPill(title: "Audio", isSelected: selectedFilter == "AUDIO", theme: theme) {
                        selectedFilter = "AUDIO"
                    }
                    Spacer()
                }
                .padding(.horizontal, 16)
            }

            if filteredItems.isEmpty {
                Spacer()
                Text("No Downloads Yet")
                    .font(.headline)
                    .foregroundColor(.white)
                Text("Downloaded videos & audio appear here\nfor offline playback.")
                    .font(.caption)
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                Spacer()
            } else {
                List {
                    ForEach(filteredItems) { item in
                        HStack {
                            Text(item.isAudio ? "MP3" : "MP4")
                                .font(.caption2.bold())
                                .foregroundColor(item.isAudio ? Color(hex: 0xA78BFA) : theme.primary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background((item.isAudio ? Color(hex: 0x8B5CF6) : theme.primary).opacity(0.2))
                                .cornerRadius(8)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.title)
                                    .font(.subheadline.bold())
                                    .foregroundColor(.white)
                                    .lineLimit(2)
                                Text("\(item.quality) • \(item.sizeText) • \(item.dateText)")
                                    .font(.caption2)
                                    .foregroundColor(.gray)
                            }
                            Spacer()

                            Button {
                                playingItem = item
                            } label: {
                                Image(systemName: "play.circle.fill")
                                    .font(.title2)
                                    .foregroundColor(theme.primary)
                            }
                            .buttonStyle(.plain)

                            Button {
                                shareURL = item.fileURL
                            } label: {
                                Image(systemName: "square.and.arrow.up")
                                    .foregroundColor(.white)
                            }
                            .buttonStyle(.plain)
                        }
                        .listRowBackground(theme.surface)
                        .swipeActions {
                            Button(role: .destructive) {
                                downloadEngine.deleteItem(item)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
        }
        .background(theme.background.ignoresSafeArea())
        .fullScreenCover(item: $playingItem) { item in
            OfflinePlayerSheet(fileURL: item.fileURL, title: item.title)
        }
        .sheet(item: Binding(
            get: { shareURL.map { IdentifiableURL(url: $0) } },
            set: { shareURL = $0?.url }
        )) { wrapper in
            ShareSheet(items: [wrapper.url])
        }
    }
}

private struct FilterPill: View {
    let title: String
    let isSelected: Bool
    let theme: YogiThemePreset
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            Text(title)
                .font(.caption.bold())
                .foregroundColor(isSelected ? theme.primary : .gray)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? theme.primary.opacity(0.18) : Color.white.opacity(0.06))
                .cornerRadius(16)
        }
    }
}

private struct OfflinePlayerSheet: View {
    let fileURL: URL
    let title: String
    @Environment(\.dismiss) private var dismiss
    @State private var player: AVPlayer? = nil

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black.ignoresSafeArea()
            if let player = player {
                VideoPlayer(player: player)
                    .ignoresSafeArea()
            }
            Button {
                player?.pause()
                dismiss()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "xmark.circle.fill")
                    Text(title).lineLimit(1)
                }
                .foregroundColor(.white)
                .padding(10)
                .background(Color.black.opacity(0.6))
                .cornerRadius(12)
            }
            .padding()
        }
        .onAppear {
            let p = AVPlayer(url: fileURL)
            p.play()
            player = p
        }
        .onDisappear {
            player?.pause()
            player = nil
        }
    }
}

private struct IdentifiableURL: Identifiable {
    let id = UUID()
    let url: URL
}

private struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
