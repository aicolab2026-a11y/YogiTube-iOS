import SwiftUI
import WebKit

struct WatchView: View {
    @ObservedObject var settingsStore: YogiSettingsStore
    @ObservedObject var downloadEngine: YogiDownloadEngine
    let onOpenInDownloader: (String) -> Void

    @State private var currentURL: URL = URL(string: "https://m.youtube.com")!
    @State private var pageTitle: String = "YogiTube"
    @State private var canGoBack: Bool = false
    @State private var isLoading: Bool = true
    @State private var showQualitySheet: Bool = false
    @State private var showSleepDialog: Bool = false
    @State private var sleepMinutesLeft: Int? = nil
    @State private var sleepTimerTask: Task<Void, Never>? = nil
    @State private var fabOffset: CGSize = .zero
    @State private var webViewAction: WebViewAction? = nil

    enum WebViewAction: Equatable {
        case goBack
        case reload
        case goHome
        case pauseAll
        case updatePrefs(accent: String, hideShorts: Bool, hideComments: Bool, sb: Bool)
    }

    private var theme: YogiThemePreset { settingsStore.settings.themePreset }
    private var isDownloadable: Bool {
        YogiDownloadEngine.extractYouTubeVideoId(currentURL.absoluteString) != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            // Pro Top Bar
            HStack(spacing: 8) {
                if canGoBack {
                    Button { webViewAction = .goBack } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                    }
                }

                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(LinearGradient(colors: [theme.primary, theme.secondary], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 24, height: 24)
                        .overlay(
                            Image(systemName: "play.fill")
                                .font(.system(size: 11))
                                .foregroundColor(.white)
                        )
                    Text("Yogi")
                        .font(.system(size: 17, weight: .black))
                        .foregroundColor(.white)
                    + Text("Tube")
                        .font(.system(size: 17, weight: .black))
                        .foregroundColor(theme.primary)

                    Text("AD-FREE")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(Color(hex: 0x4ADE80))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color(hex: 0x22C55E).opacity(0.15))
                        .cornerRadius(6)
                }

                Spacer()

                Button { showSleepDialog = true } label: {
                    Image(systemName: "moon.zzz.fill")
                        .font(.system(size: 16))
                        .foregroundColor(sleepMinutesLeft != nil ? theme.primary : .white)
                }

                Button { webViewAction = .goHome } label: {
                    Image(systemName: "house.fill")
                        .font(.system(size: 16))
                        .foregroundColor(.white)
                }

                Button { webViewAction = .reload } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 16))
                        .foregroundColor(.white)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(theme.surface)

            if isLoading {
                ProgressView()
                    .progressViewStyle(.linear)
                    .tint(theme.primary)
            }

            ZStack(alignment: .bottomTrailing) {
                YogiWebView(
                    initialURL: URL(string: "https://m.youtube.com")!,
                    settings: settingsStore.settings,
                    action: $webViewAction,
                    currentURL: $currentURL,
                    pageTitle: $pageTitle,
                    canGoBack: $canGoBack,
                    isLoading: $isLoading
                )

                if isDownloadable {
                    ZStack {
                        if let dl = downloadEngine.activeDownload, dl.progress > 0 {
                            Circle()
                                .trim(from: 0, to: dl.progress)
                                .stroke(Color(hex: 0x4ADE80), lineWidth: 3)
                                .frame(width: 60, height: 60)
                                .rotationEffect(.degrees(-90))
                        }

                        Button {
                            showQualitySheet = true
                        } label: {
                            Group {
                                if let dl = downloadEngine.activeDownload, dl.progress > 0 {
                                    Text("\(Int(dl.progress * 100))%")
                                        .font(.system(size: 11, weight: .black))
                                } else {
                                    Image(systemName: "arrow.down.circle.fill")
                                        .font(.system(size: 24))
                                }
                            }
                            .foregroundColor(.white)
                            .frame(width: 52, height: 52)
                            .background(LinearGradient(colors: [theme.primary, theme.secondary], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .clipShape(Circle())
                            .shadow(radius: 6)
                        }
                    }
                    .offset(fabOffset)
                    .gesture(
                        DragGesture()
                            .onChanged { value in fabOffset = value.translation }
                    )
                    .padding(.trailing, 16)
                    .padding(.bottom, 20)
                }
            }
        }
        .background(theme.background.ignoresSafeArea())
        .onChange(of: settingsStore.settings.themePreset) { _ in syncPrefsToWeb() }
        .onChange(of: settingsStore.settings.hideShorts) { _ in syncPrefsToWeb() }
        .onChange(of: settingsStore.settings.hideComments) { _ in syncPrefsToWeb() }
        .onChange(of: settingsStore.settings.sponsorBlockEnabled) { _ in syncPrefsToWeb() }
        .sheet(isPresented: $showQualitySheet) {
            QuickDownloadSheet(
                title: pageTitle.replacingOccurrences(of: " - YogiTube", with: "").replacingOccurrences(of: " - YouTube", with: ""),
                theme: theme,
                onSelect: { quality in
                    showQualitySheet = false
                    downloadEngine.startDownload(sourceURL: currentURL.absoluteString, title: pageTitle, quality: quality)
                },
                onOpenFullDownloader: {
                    showQualitySheet = false
                    onOpenInDownloader(currentURL.absoluteString)
                }
            )
            .presentationDetents([.medium])
        }
        .confirmationDialog("Sleep Timer", isPresented: $showSleepDialog) {
            Button("15 minutes") { startSleepTimer(15) }
            Button("30 minutes") { startSleepTimer(30) }
            Button("60 minutes") { startSleepTimer(60) }
            if sleepMinutesLeft != nil {
                Button("Turn Off Timer", role: .destructive) { sleepMinutesLeft = nil }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func syncPrefsToWeb() {
        let s = settingsStore.settings
        webViewAction = .updatePrefs(
            accent: s.themePreset.primaryHex,
            hideShorts: s.hideShorts,
            hideComments: s.hideComments,
            sb: s.sponsorBlockEnabled
        )
    }

    private func startSleepTimer(_ minutes: Int) {
        sleepTimerTask?.cancel()
        sleepMinutesLeft = minutes
        sleepTimerTask = Task {
            while let mins = sleepMinutesLeft, mins > 0, !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 60_000_000_000)
                guard !Task.isCancelled else { return }
                if let current = sleepMinutesLeft {
                    sleepMinutesLeft = current - 1
                }
            }
            if !Task.isCancelled && sleepMinutesLeft == 0 {
                sleepMinutesLeft = nil
                webViewAction = .pauseAll
            }
        }
    }
}

private struct QuickDownloadSheet: View {
    let title: String
    let theme: YogiThemePreset
    let onSelect: (QualityOption) -> Void
    let onOpenFullDownloader: () -> Void

    private let options = [
        QualityOption(id: "1080", label: "1080p HD", subtitle: "Full HD MP4", isAudioOnly: false),
        QualityOption(id: "720", label: "720p HD", subtitle: "Crisp HD MP4", isAudioOnly: false),
        QualityOption(id: "480", label: "480p", subtitle: "Balanced MP4", isAudioOnly: false),
        QualityOption(id: "audio", label: "MP3 Audio", subtitle: "High Quality Audio", isAudioOnly: true)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Quick Download")
                .font(.headline)
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(1)

            ForEach(options) { opt in
                Button {
                    onSelect(opt)
                } label: {
                    HStack {
                        Image(systemName: opt.isAudioOnly ? "music.note" : "video.fill")
                            .foregroundColor(opt.isAudioOnly ? theme.secondary : theme.primary)
                        Text(opt.label)
                            .fontWeight(.semibold)
                        Spacer()
                        Image(systemName: "arrow.down.circle")
                            .foregroundColor(theme.primary)
                    }
                    .padding(12)
                    .background(Color.secondary.opacity(0.12))
                    .cornerRadius(12)
                }
                .buttonStyle(.plain)
            }

            Button("More Options", action: onOpenFullDownloader)
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
        }
        .padding(20)
    }
}

struct YogiWebView: UIViewRepresentable {
    let initialURL: URL
    let settings: YogiSettings
    @Binding var action: WatchView.WebViewAction?
    @Binding var currentURL: URL
    @Binding var pageTitle: String
    @Binding var canGoBack: Bool
    @Binding var isLoading: Bool

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.allowsPictureInPictureMediaPlayback = true

        let js = YogiAdBlockScript.buildDocumentStartJS(
            accentHex: settings.themePreset.primaryHex,
            hideShorts: settings.hideShorts,
            hideComments: settings.hideComments,
            sponsorBlockEnabled: settings.sponsorBlockEnabled
        )
        let userScript = WKUserScript(source: js, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        config.userContentController.addUserScript(userScript)

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = .black
        context.coordinator.observe(webView)
        webView.load(URLRequest(url: initialURL))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard let act = action else { return }
        DispatchQueue.main.async {
            self.action = nil
        }
        switch act {
        case .goBack:
            if webView.canGoBack { webView.goBack() }
        case .reload:
            webView.reload()
        case .goHome:
            webView.load(URLRequest(url: URL(string: "https://m.youtube.com")!))
        case .pauseAll:
            webView.evaluateJavaScript("document.querySelectorAll('video').forEach(function(v){v.pause();});")
        case .updatePrefs(let accent, let hs, let hc, let sb):
            webView.evaluateJavaScript("window.__yogiAccent='\(accent)'; window.__yogiHideShorts=\(hs); window.__yogiHideComments=\(hc); window.__yogiSponsorBlock=\(sb);")
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        let parent: YogiWebView
        private var urlObs: NSKeyValueObservation?
        private var titleObs: NSKeyValueObservation?
        private var backObs: NSKeyValueObservation?

        init(_ parent: YogiWebView) { self.parent = parent }

        func observe(_ webView: WKWebView) {
            urlObs = webView.observe(\.url, options: [.new]) { [weak self] wv, _ in
                DispatchQueue.main.async {
                    if let url = wv.url { self?.parent.currentURL = url }
                }
            }
            titleObs = webView.observe(\.title, options: [.new]) { [weak self] wv, _ in
                DispatchQueue.main.async {
                    if let t = wv.title, !t.isEmpty { self?.parent.pageTitle = t }
                }
            }
            backObs = webView.observe(\.canGoBack, options: [.new]) { [weak self] wv, _ in
                DispatchQueue.main.async {
                    self?.parent.canGoBack = wv.canGoBack
                }
            }
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if let url = navigationAction.request.url, YogiAdBlockScript.shouldBlockURL(url) {
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            parent.isLoading = true
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            parent.isLoading = false
            parent.canGoBack = webView.canGoBack
            if let url = webView.url { parent.currentURL = url }
            if let title = webView.title, !title.isEmpty { parent.pageTitle = title }
        }
    }
}
