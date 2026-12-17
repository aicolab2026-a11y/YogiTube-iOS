import Foundation

enum YogiAdBlockScript {
    static func buildDocumentStartJS(
        accentHex: String,
        hideShorts: Bool,
        hideComments: Bool,
        sponsorBlockEnabled: Bool
    ) -> String {
        return """
        (function() {
            window.__yogiAccent = '\(accentHex)';
            window.__yogiHideShorts = \(hideShorts ? "true" : "false");
            window.__yogiHideComments = \(hideComments ? "true" : "false");
            window.__yogiSponsorBlock = \(sponsorBlockEnabled ? "true" : "false");

            if (window.__yogiIosEngineV1) return;
            window.__yogiIosEngineV1 = true;

            function stripAdData(data) {
                if (!data || typeof data !== 'object') return data;
                try {
                    if (data.adPlacements) delete data.adPlacements;
                    if (data.playerAds) delete data.playerAds;
                    if (data.adSlots) delete data.adSlots;
                    if (data.adBreakHeartbeatParams) delete data.adBreakHeartbeatParams;
                    if (data.playerConfig && data.playerConfig.adsConfig) {
                        delete data.playerConfig.adsConfig;
                    }
                    if (data.playerResponse && typeof data.playerResponse === 'object') {
                        stripAdData(data.playerResponse);
                    }
                    if (data.response && typeof data.response === 'object') {
                        stripAdData(data.response);
                    }
                } catch(e) {}
                return data;
            }

            // 1. JSON.parse & Response.prototype.json hooks (uBlock json-prune style)
            try {
                const origParse = JSON.parse;
                JSON.parse = function() {
                    const res = origParse.apply(this, arguments);
                    if (res && typeof res === 'object') {
                        if (Array.isArray(res)) {
                            for (let i = 0; i < res.length; i++) {
                                if (res[i] && typeof res[i] === 'object') stripAdData(res[i]);
                            }
                        } else if (res.adPlacements || res.playerAds || res.adSlots || res.playerResponse || res.response) {
                            stripAdData(res);
                        }
                    }
                    return res;
                };
            } catch(e) {}

            if (typeof Response !== 'undefined' && Response.prototype && Response.prototype.json) {
                try {
                    const origRespJson = Response.prototype.json;
                    Response.prototype.json = function() {
                        return origRespJson.apply(this, arguments).then(function(res) {
                            if (res && typeof res === 'object') {
                                if (Array.isArray(res)) {
                                    for (let i = 0; i < res.length; i++) {
                                        if (res[i] && typeof res[i] === 'object') stripAdData(res[i]);
                                    }
                                } else if (res.adPlacements || res.playerAds || res.adSlots || res.playerResponse || res.response) {
                                    stripAdData(res);
                                }
                            }
                            return res;
                        });
                    };
                } catch(e) {}
            }

            // 2. ytInitialPlayerResponse & XHR hooks
            try {
                let _pr = window.ytInitialPlayerResponse;
                if (_pr) stripAdData(_pr);
                Object.defineProperty(window, 'ytInitialPlayerResponse', {
                    get: function() { return _pr; },
                    set: function(v) { _pr = stripAdData(v); },
                    configurable: true
                });
            } catch(e) {}

            try {
                const origOpen = XMLHttpRequest.prototype.open;
                XMLHttpRequest.prototype.open = function(method, url) {
                    this.__yogiUrl = typeof url === 'string' ? url : '';
                    return origOpen.apply(this, arguments);
                };
                const respDesc = Object.getOwnPropertyDescriptor(XMLHttpRequest.prototype, 'response');
                if (respDesc && respDesc.get) {
                    Object.defineProperty(XMLHttpRequest.prototype, 'response', {
                        get: function() {
                            const raw = respDesc.get.call(this);
                            if (this.__yogiUrl && (this.__yogiUrl.includes('/youtubei/v1/player') || this.__yogiUrl.includes('pbj=1'))) {
                                if (raw && typeof raw === 'object') {
                                    if (Array.isArray(raw)) {
                                        for (let i = 0; i < raw.length; i++) stripAdData(raw[i]);
                                    } else {
                                        stripAdData(raw);
                                    }
                                }
                            }
                            return raw;
                        },
                        configurable: true
                    });
                }
            } catch(e) {}

            // 3. Background visibility lock
            try {
                Object.defineProperty(Document.prototype, 'hidden', { get: function() { return false; }, configurable: true });
                Object.defineProperty(Document.prototype, 'visibilityState', { get: function() { return 'visible'; }, configurable: true });
                ['visibilitychange', 'webkitvisibilitychange', 'pagehide', 'blur'].forEach(function(evt) {
                    window.addEventListener(evt, function(e) { e.stopImmediatePropagation(); }, true);
                    document.addEventListener(evt, function(e) { e.stopImmediatePropagation(); }, true);
                });
            } catch(e) {}

            // 4. CSS injection for Ad overlays, Open-in-App promos, and YogiTube branding
            function injectCss() {
                if (!document.getElementById('yogi-ios-css')) {
                    const s = document.createElement('style');
                    s.id = 'yogi-ios-css';
                    s.textContent = `
                        .video-ads, .ytp-ad-module, .ytp-ad-overlay-container,
                        .ytp-ad-player-overlay, ytm-promoted-sparkles-web-renderer,
                        ytm-promoted-video-renderer, ytm-ad-slot-renderer,
                        ytm-in-feed-ad-layout-renderer, ytm-mealbar-promo-renderer,
                        ytm-upsell-dialog-renderer, ytm-open-app-button-renderer,
                        ytm-app-upsell-banner-renderer, .open-in-app-banner,
                        a[href^="intent://"], button[aria-label*="Open app" i],
                        a[aria-label*="Open app" i], button[aria-label*="Open in app" i] {
                            display: none !important;
                        }
                    `;
                    (document.head || document.documentElement).appendChild(s);
                }

                let ps = document.getElementById('yogi-ios-prefs');
                if (!ps) {
                    ps = document.createElement('style');
                    ps.id = 'yogi-ios-prefs';
                    (document.head || document.documentElement).appendChild(ps);
                }
                let pcss = '';
                if (window.__yogiHideShorts) {
                    pcss += 'ytm-reel-shelf-renderer, ytm-rich-section-renderer:has(ytm-reel-shelf-renderer), ytm-pivot-bar-item-renderer:has([aria-label*="Shorts"]) { display: none !important; } ';
                }
                if (window.__yogiHideComments) {
                    pcss += 'ytm-comments-entry-point-header-renderer, ytm-item-section-renderer[section-identifier="comments-entry-point"] { display: none !important; } ';
                }
                if (ps.textContent !== pcss) ps.textContent = pcss;
            }

            function applyBranding() {
                try {
                    if (document.title && document.title.indexOf('YouTube') !== -1) {
                        document.title = document.title.replace(/YouTube/g, 'YogiTube');
                    }
                    ['ytm-logo-entity', 'ytm-home-logo', '#home-icon', 'a#header-logo', 'a.mobile-topbar-logo'].forEach(function(sel) {
                        const el = document.querySelector(sel);
                        if (el && !el.querySelector('.yogi-brand-pill')) {
                            el.setAttribute('aria-label', 'YogiTube');
                            el.innerHTML = '<span style="display:inline-flex;align-items:center;gap:6px;font-family:-apple-system,sans-serif;font-weight:800;font-size:17px;color:#fff;"><span class="yogi-brand-pill" style="display:inline-flex;align-items:center;justify-content:center;width:24px;height:18px;border-radius:5px;background:' + (window.__yogiAccent || '#FF0033') + ';color:#fff;font-size:10px;">&#9654;</span><span>YogiTube</span></span>';
                        }
                    });
                    document.querySelectorAll('input[name="search_query"], input.searchbox-input, input[placeholder*="YouTube"]').forEach(function(inp) {
                        if (inp.placeholder && inp.placeholder.indexOf('YouTube') !== -1) {
                            inp.placeholder = inp.placeholder.replace(/YouTube/g, 'YogiTube');
                        }
                    });
                    document.querySelectorAll('a, button, ytm-button-renderer').forEach(function(node) {
                        const t = (node.textContent || '').trim().toLowerCase();
                        if (t === 'open app' || t === 'open in app' || t === 'open in youtube' || t === 'get youtube') {
                            node.style.setProperty('display', 'none', 'important');
                        }
                    });
                } catch(e) {}
            }

            function handleAdsAndSponsorBlock() {
                const player = document.getElementById('movie_player') || document.querySelector('.html5-video-player');
                const isAd = !!(player && (player.classList.contains('ad-showing') || player.classList.contains('ad-interrupting')));
                const v = document.querySelector('video');
                if (isAd) {
                    document.querySelectorAll('.ytp-ad-skip-button, .ytp-ad-skip-button-modern, .ytp-skip-ad-button').forEach(function(b) {
                        try { b.click(); } catch(e) {}
                    });
                    if (player && typeof player.skipAd === 'function') {
                        try { player.skipAd(); } catch(e) {}
                    }
                    if (v) {
                        v.muted = true;
                        v.__yogiMuted = true;
                        try { v.playbackRate = 4.0; } catch(e) {}
                    }
                } else if (v) {
                    if (v.playbackRate > 2.0) v.playbackRate = 1.0;
                    if (v.__yogiMuted) { v.muted = false; v.__yogiMuted = false; }
                    if (window.__yogiSponsorBlock && !isNaN(v.currentTime)) {
                        const m = (location.href || '').match(/[?&]v=([a-zA-Z0-9_-]{11})/);
                        const vid = m ? m[1] : null;
                        if (vid && window.__yogiSbVid !== vid) {
                            window.__yogiSbVid = vid;
                            window.__yogiSbSegs = [];
                            fetch('https://sponsor.ajay.app/api/skipSegments?videoID=' + vid + '&categories=["sponsor","intro","outro","selfpromo"]')
                                .then(function(r) { return r.ok ? r.json() : []; })
                                .then(function(s) { if (Array.isArray(s)) window.__yogiSbSegs = s; })
                                .catch(function() {});
                        }
                        const segs = window.__yogiSbSegs || [];
                        for (let i = 0; i < segs.length; i++) {
                            const seg = segs[i].segment;
                            if (seg && v.currentTime >= seg[0] && v.currentTime < seg[1] - 0.3) {
                                v.currentTime = seg[1];
                                break;
                            }
                        }
                    }
                }
            }

            setInterval(handleAdsAndSponsorBlock, 180);
            setInterval(function() { injectCss(); applyBranding(); }, 500);
        })();
        """
    }

    static let blockedHosts: Set<String> = [
        "doubleclick.net",
        "googlesyndication.com",
        "googleadservices.com",
        "adservice.google.com",
        "google-analytics.com",
        "googletagmanager.com"
    ]

    static func shouldBlockURL(_ url: URL) -> Bool {
        let host = (url.host ?? "").lowercased()
        if blockedHosts.contains(where: { host == $0 || host.hasSuffix(".\($0)") }) || host.hasPrefix("adservice.google.") {
            return true
        }
        let s = url.absoluteString.lowercased()
        return s.contains("/pagead/") ||
            s.contains("/ptracking") ||
            s.contains("/api/stats/ads") ||
            s.contains("/youtubei/v1/player/ad_break") ||
            s.contains("/get_midroll_info")
    }
}
