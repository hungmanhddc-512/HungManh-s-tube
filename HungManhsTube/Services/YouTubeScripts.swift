import Foundation
import WebKit

struct YouTubeScriptConfig: Equatable {
    let adBlockEnabled: Bool
    let backgroundAudioEnabled: Bool
    let pipEnabled: Bool
    let hideShortsEnabled: Bool
    let sponsorBlockEnabled: Bool
    let autoDismissContinueWatching: Bool
}

enum YouTubeScripts {
    static let messageHandlerName = "hmTube"

    static func makeScripts(config: YouTubeScriptConfig) -> [WKUserScript] {
        var scripts: [WKUserScript] = []

        // 1. Vietnamese locale, DNS preconnect, early CSS & "Hùng Mạnh's Tube" branding (Document Start)
        scripts.append(
            WKUserScript(
                source: earlyBootstrapJS(
                    adBlockEnabled: config.adBlockEnabled,
                    hideShortsEnabled: config.hideShortsEnabled
                ),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            )
        )

        // 2. Zero-copy Fast Ad & Shorts Payload Pruner (Document Start)
        if config.adBlockEnabled || config.hideShortsEnabled {
            scripts.append(
                WKUserScript(
                    source: payloadPrunerJS(
                        adBlockEnabled: config.adBlockEnabled,
                        hideShortsEnabled: config.hideShortsEnabled
                    ),
                    injectionTime: .atDocumentStart,
                    forMainFrameOnly: false
                )
            )
        }

        // 3. Seamless Lock-Screen Background Audio, PiP & Sleep Timer Bridge (Document Start)
        scripts.append(
            WKUserScript(
                source: mediaControllerJS(
                    backgroundAudioEnabled: config.backgroundAudioEnabled,
                    pipEnabled: config.pipEnabled,
                    autoDismissContinueWatching: config.autoDismissContinueWatching
                ),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: false
            )
        )

        // 4. Targeted Fallback Ad Guard, Brand Header Replacer, Shorts Sweeper & SponsorBlock (Document End)
        scripts.append(
            WKUserScript(
                source: runtimeEnhancerJS(
                    adBlockEnabled: config.adBlockEnabled,
                    hideShortsEnabled: config.hideShortsEnabled,
                    sponsorBlockEnabled: config.sponsorBlockEnabled
                ),
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            )
        )

        return scripts
    }

    // MARK: - 1. Early Vietnamese Locale, Preconnect, Zero-FOUC CSS & Hùng Mạnh's Tube Branding (Document Start)

    static func earlyBootstrapJS(adBlockEnabled: Bool, hideShortsEnabled: Bool) -> String {
        var cssParts: [String] = [
            """
            /* Immediately hide original YouTube header logo & country code (Mobile + Desktop macOS) */
            ytm-home-logo svg,
            ytm-home-logo yt-icon,
            ytm-home-logo c3-icon,
            ytm-home-logo .yt-icon-shape,
            ytm-home-logo #country-code,
            .mobile-topbar-header-endpoint svg,
            .mobile-topbar-header-endpoint yt-icon,
            .mobile-topbar-header-endpoint c3-icon,
            .mobile-topbar-header-endpoint .yt-icon-shape,
            .mobile-topbar-header-endpoint #country-code,
            #home-icon svg,
            #home-icon .yt-icon-shape,
            ytd-topbar-logo-renderer svg,
            ytd-topbar-logo-renderer yt-icon,
            ytd-topbar-logo-renderer #logo-icon,
            ytd-topbar-logo-renderer #country-code,
            ytd-topbar-logo-renderer .ytd-topbar-logo-renderer#country-code,
            ytm-mobile-topbar-renderer .open-app-button,
            ytm-mobile-topbar-renderer [href*="open_app"],
            button[aria-label*="Mở ứng dụng"],
            a[aria-label*="Mở ứng dụng"] {
              display: none !important;
            }

            ytm-home-logo,
            .mobile-topbar-header-endpoint,
            ytd-topbar-logo-renderer,
            ytd-topbar-logo-renderer a#logo {
              display: inline-flex !important;
              align-items: center !important;
              width: auto !important;
              max-width: 240px !important;
              overflow: visible !important;
              text-decoration: none !important;
            }

            /* Instant pre-hydration fallback title before DOM branding badge mounts */
            ytm-home-logo:not([data-hmtube-branded="1"])::before,
            .mobile-topbar-header-endpoint:not([data-hmtube-branded="1"])::before,
            ytd-topbar-logo-renderer a#logo:not([data-hmtube-branded="1"])::before {
              content: "Hùng Mạnh's Tube";
              font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", sans-serif;
              font-size: 16px;
              font-weight: 700;
              letter-spacing: -0.3px;
              white-space: nowrap;
              color: currentColor;
              padding-left: 6px;
            }

            .hmtube-brand-wrap {
              display: inline-flex !important;
              align-items: center !important;
              gap: 6px !important;
              padding: 0 4px 0 2px !important;
              white-space: nowrap !important;
              line-height: 1 !important;
            }

            .hmtube-brand-icon {
              display: inline-flex !important;
              align-items: center !important;
              justify-content: center !important;
              width: 24px !important;
              height: 17px !important;
              border-radius: 5px !important;
              background: #FF0000 !important;
              flex-shrink: 0 !important;
            }

            .hmtube-brand-icon::after {
              content: "";
              display: block;
              width: 0;
              height: 0;
              margin-left: 2px;
              border-top: 4px solid transparent;
              border-bottom: 4px solid transparent;
              border-left: 7px solid #FFFFFF;
            }

            .hmtube-brand-text {
              font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", sans-serif !important;
              font-size: 16px !important;
              font-weight: 700 !important;
              letter-spacing: -0.3px !important;
              white-space: nowrap !important;
              color: currentColor !important;
            }
            """
        ]

        if adBlockEnabled {
            cssParts.append(
                """
                ytm-promoted-sparkles-web-renderer,
                ytm-promoted-video-renderer,
                ytm-in-feed-ad-layout-renderer,
                ytm-ad-slot-renderer,
                ad-slot-renderer,
                ytm-companion-ad-renderer,
                ytm-statement-banner-renderer,
                ytm-mealbar-promo-renderer,
                ytm-upsell-dialog-renderer,
                ytm-brand-video-singleton-renderer,
                ytd-ad-slot-renderer,
                ytd-promoted-sparkles-web-renderer,
                ytd-promoted-video-renderer,
                ytd-in-feed-ad-layout-renderer,
                ytd-banner-promo-renderer,
                ytd-statement-banner-renderer,
                ytd-action-companion-ad-renderer,
                ytd-display-ad-renderer,
                ytd-masthead-ad-v3-renderer,
                ytd-player-legacy-desktop-watch-ads-renderer,
                ytd-mealbar-promo-renderer,
                ytd-enforcement-message-view-model,
                tp-yt-paper-dialog:has(ytd-enforcement-message-view-model),
                ytd-engagement-panel-section-list-renderer[target-id="engagement-panel-ads"],
                #player-ads,
                #masthead-ad,
                .ad-container,
                .upsell-dialog-lightbox,
                .ytp-ad-overlay-container,
                .ytp-ad-message-container,
                .ytp-ad-action-interstitial,
                .ytp-ad-player-overlay,
                .ytp-ad-player-overlay-layout,
                .ytp-ad-preview-container,
                .ytp-ad-skip-button-container,
                .ytp-ad-skip-button-slot,
                .ytp-ad-module {
                  display: none !important;
                  height: 0 !important;
                  min-height: 0 !important;
                  margin: 0 !important;
                  padding: 0 !important;
                  opacity: 0 !important;
                  pointer-events: none !important;
                }
                """
            )
        }

        if hideShortsEnabled {
            cssParts.append(
                """
                ytm-reel-shelf-renderer,
                ytm-shorts-lockup-view-model,
                ytm-shorts-lockup-view-model-v2,
                ytm-pivot-bar-item-renderer:has(.pivot-shorts),
                ytm-pivot-bar-item-renderer:has(a[href^="/shorts"]),
                ytm-rich-section-renderer:has(ytm-reel-shelf-renderer),
                ytm-rich-section-renderer:has(ytm-shorts-lockup-view-model),
                ytm-rich-section-renderer:has(ytm-shorts-lockup-view-model-v2),
                grid-shelf-view-model:has(ytm-shorts-lockup-view-model),
                grid-shelf-view-model:has(ytm-shorts-lockup-view-model-v2),
                ytd-reel-shelf-renderer,
                ytd-rich-section-renderer:has(ytd-rich-shelf-renderer[is-shorts]),
                ytd-guide-entry-renderer:has(a[title="Shorts"]),
                ytd-mini-guide-entry-renderer[aria-label="Shorts"],
                ytd-mini-guide-entry-renderer:has(a[title="Shorts"]),
                ytd-rich-item-renderer:has(a[href^="/shorts"]),
                ytd-video-renderer:has(a[href^="/shorts"]) {
                  display: none !important;
                  height: 0 !important;
                  margin: 0 !important;
                  padding: 0 !important;
                }
                """
            )
        }

        let escapedCSS = cssParts.joined(separator: "\n")
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "`", with: "\\`")

        return #"""
        (function() {
          'use strict';
          if (window.__hmTubeEarlyInstalled) return;
          window.__hmTubeEarlyInstalled = true;

          var BRAND = "Hùng Mạnh's Tube";

          // 1. Keep YouTube strictly in Vietnamese (hl=vi, gl=VN) without overwriting theme flags.
          try {
            if (location.hostname && location.hostname.indexOf('youtube.com') !== -1) {
              var cookies = document.cookie || '';
              var match = cookies.match(/(?:^|;\s*)PREF=([^;]*)/);
              var pref = match ? match[1] : '';
              var parts = pref ? pref.split('&').filter(Boolean) : [];
              var map = {};
              for (var i = 0; i < parts.length; i++) {
                var idx = parts[i].indexOf('=');
                if (idx > 0) {
                  map[parts[i].slice(0, idx)] = parts[i].slice(idx + 1);
                }
              }
              if (map.hl !== 'vi' || map.gl !== 'VN') {
                map.hl = 'vi';
                map.gl = 'VN';
                var nextPref = Object.keys(map).map(function(k) { return k + '=' + map[k]; }).join('&');
                document.cookie = 'PREF=' + nextPref + '; domain=.youtube.com; path=/; max-age=31536000; SameSite=Lax';
              }
            }
          } catch (_) {}

          // 2. Rewrite document.title globally so "YouTube" is always replaced by "Hùng Mạnh's Tube".
          try {
            var titleDesc = Object.getOwnPropertyDescriptor(Document.prototype, 'title') ||
                            Object.getOwnPropertyDescriptor(HTMLDocument.prototype, 'title');
            if (titleDesc && titleDesc.configurable && titleDesc.set && titleDesc.get) {
              Object.defineProperty(document, 'title', {
                configurable: true,
                get: function() {
                  return titleDesc.get.call(this);
                },
                set: function(val) {
                  var cleaned = typeof val === 'string'
                    ? val.replace(/\bYouTube\b/gi, BRAND)
                    : val;
                  titleDesc.set.call(this, cleaned);
                }
              });
            }
            if (document.title && /youtube/i.test(document.title)) {
              document.title = document.title.replace(/\bYouTube\b/gi, BRAND);
            }
          } catch (_) {}

          // 3. Inject early CSS + DNS/TLS preconnect hints for faster video & thumbnail loading.
          var cssText = `__CSS_TEXT__`;
          var injectEarlyHead = function() {
            var root = document.head || document.documentElement;
            if (!root) return;

            if (cssText && !document.getElementById('hmtube-early-style')) {
              var style = document.createElement('style');
              style.id = 'hmtube-early-style';
              style.textContent = cssText;
              root.appendChild(style);
            }

            if (!document.getElementById('hmtube-preconnect-1')) {
              var hints = [
                { id: 'hmtube-preconnect-1', rel: 'preconnect', href: 'https://i.ytimg.com', cors: true },
                { id: 'hmtube-preconnect-2', rel: 'preconnect', href: 'https://yt3.ggpht.com', cors: true },
                { id: 'hmtube-preconnect-3', rel: 'dns-prefetch', href: 'https://googlevideo.com', cors: false }
              ];
              for (var j = 0; j < hints.length; j++) {
                var link = document.createElement('link');
                link.id = hints[j].id;
                link.rel = hints[j].rel;
                link.href = hints[j].href;
                if (hints[j].cors) link.crossOrigin = 'anonymous';
                root.appendChild(link);
              }
            }
          };

          if (document.head || document.documentElement) {
            injectEarlyHead();
          } else {
            document.addEventListener('DOMContentLoaded', injectEarlyHead, { once: true });
          }
        })();
        """#.replacingOccurrences(of: "__CSS_TEXT__", with: escapedCSS)
    }

    // MARK: - 2. Zero-Copy High-Speed Ad & Shorts Payload Pruner (Document Start)

    static func payloadPrunerJS(adBlockEnabled: Bool, hideShortsEnabled: Bool) -> String {
        return #"""
        (function() {
          'use strict';
          if (window.__hmTubePrunerInstalled) return;
          window.__hmTubePrunerInstalled = true;

          const BLOCK_ADS = __BLOCK_ADS__;
          const HIDE_SHORTS = __HIDE_SHORTS__;
          const origJSONParse = JSON.parse;

          const AD_PLAYER_KEYS = [
            'adPlacements',
            'playerAds',
            'adSlots',
            'adBreakParams',
            'adBreakHeartbeatParams'
          ];

          const AD_RENDERER_KEYS = [
            'adSlotRenderer',
            'promotedSparklesWebRenderer',
            'promotedSparklesTextSearchRenderer',
            'promotedVideoRenderer',
            'compactPromotedVideoRenderer',
            'inFeedAdLayoutRenderer',
            'actionCompanionAdRenderer',
            'displayAdRenderer',
            'statementBannerRenderer',
            'brandVideoSingletonRenderer',
            'mastheadAdRenderer',
            'mealbarPromoRenderer',
            'upsellDialogRenderer',
            'adBlockMessageViewModel',
            'bkaEnforcementMessageViewModel',
            'enforcementMessageViewModel'
          ];

          const SHORTS_RENDERER_KEYS = [
            'reelShelfRenderer',
            'reelItemRenderer',
            'shortsLockupViewModel'
          ];

          // Giant subtrees that never contain ads or Shorts — skipping them eliminates almost all traversal work.
          const SKIP_SUBTREE_KEYS = {
            streamingData: true,
            storyboards: true,
            captions: true,
            thumbnails: true,
            thumbnail: true,
            videoDetails: true,
            microformat: true,
            colorInfo: true,
            playbackTracking: true,
            responseContext: true,
            loggingContext: true,
            trackingParams: true,
            loggingDirectives: true,
            heartbeatParams: true,
            attestation: true,
            endscreen: true,
            cards: true,
            playerConfig: true
          };

          function notifyBlocked(count) {
            if (!count || count <= 0) return;
            try {
              if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.hmTube) {
                window.webkit.messageHandlers.hmTube.postMessage({
                  type: 'adBlocked',
                  count: count
                });
              }
            } catch (_) {}
          }

          // O(1) ultra-fast pruner specifically for /youtubei/v1/player and ytInitialPlayerResponse.
          // Never walks streamingData / formats / captions / storyboards -> <0.02ms!
          function prunePlayerFast(obj) {
            if (!BLOCK_ADS || !obj || typeof obj !== 'object') return false;
            let ads = 0;
            let modified = false;

            for (let i = 0; i < AD_PLAYER_KEYS.length; i++) {
              const key = AD_PLAYER_KEYS[i];
              if (key in obj) {
                const val = obj[key];
                if (Array.isArray(val)) {
                  if (val.length > 0) {
                    ads += val.length;
                    obj[key] = [];
                    modified = true;
                  }
                } else if (val !== undefined) {
                  ads += 1;
                  delete obj[key];
                  modified = true;
                }
              }
            }

            if (obj.auxiliaryUi && obj.auxiliaryUi.messageRenderers) {
              const mr = obj.auxiliaryUi.messageRenderers;
              if ('bkaEnforcementMessageViewModel' in mr) {
                delete mr.bkaEnforcementMessageViewModel;
                ads += 1;
                modified = true;
              }
              if ('enforcementMessageViewModel' in mr) {
                delete mr.enforcementMessageViewModel;
                ads += 1;
                modified = true;
              }
            }

            if (ads > 0) notifyBlocked(ads);
            return modified;
          }

          function textNeedsPrune(text) {
            if (!text || text.length < 140) return false;
            if (BLOCK_ADS) {
              if (
                text.indexOf('adPlacements') !== -1 ||
                text.indexOf('playerAds') !== -1 ||
                text.indexOf('adSlots') !== -1 ||
                text.indexOf('adSlotRenderer') !== -1 ||
                text.indexOf('promotedVideoRenderer') !== -1 ||
                text.indexOf('promotedSparkles') !== -1 ||
                text.indexOf('inFeedAdLayoutRenderer') !== -1 ||
                text.indexOf('adBreakParams') !== -1 ||
                text.indexOf('mealbarPromoRenderer') !== -1 ||
                text.indexOf('enforcementMessageViewModel') !== -1
              ) {
                return true;
              }
            }
            if (HIDE_SHORTS) {
              if (
                text.indexOf('reelShelfRenderer') !== -1 ||
                text.indexOf('shortsLockupViewModel') !== -1 ||
                text.indexOf('FEshorts') !== -1
              ) {
                return true;
              }
            }
            return false;
          }

          function isShortsNode(obj) {
            if (!HIDE_SHORTS || !obj || typeof obj !== 'object') return false;
            for (let i = 0; i < SHORTS_RENDERER_KEYS.length; i++) {
              if (SHORTS_RENDERER_KEYS[i] in obj) return true;
            }
            if (obj.pivotBarItemRenderer && obj.pivotBarItemRenderer.pivotIdentifier === 'FEshorts') {
              return true;
            }
            if (obj.richSectionRenderer && obj.richSectionRenderer.content) {
              const c = obj.richSectionRenderer.content;
              if (c.reelShelfRenderer) return true;
              if (c.richShelfRenderer && c.richShelfRenderer.isShorts) return true;
            }
            if (obj.gridShelfViewModel && obj.gridShelfViewModel.contents) {
              const first = obj.gridShelfViewModel.contents[0];
              if (first && first.shortsLockupViewModel) return true;
            }
            return false;
          }

          function hasAdRenderer(obj) {
            if (!BLOCK_ADS || !obj || typeof obj !== 'object') return false;
            for (let i = 0; i < AD_RENDERER_KEYS.length; i++) {
              if (AD_RENDERER_KEYS[i] in obj) return true;
            }
            if (obj.itemSectionRenderer && Array.isArray(obj.itemSectionRenderer.contents)) {
              const contents = obj.itemSectionRenderer.contents;
              if (contents.length === 1 && hasAdRenderer(contents[0])) {
                return true;
              }
            }
            if (obj.richItemRenderer && obj.richItemRenderer.content) {
              if (hasAdRenderer(obj.richItemRenderer.content)) return true;
            }
            return false;
          }

          function pruneDeep(node, depth, state) {
            if (!node || typeof node !== 'object' || depth > 11) return;

            if (Array.isArray(node)) {
              for (let i = node.length - 1; i >= 0; i--) {
                const item = node[i];
                if (item && typeof item === 'object') {
                  if (hasAdRenderer(item)) {
                    node.splice(i, 1);
                    state.ads += 1;
                    state.modified = true;
                  } else if (isShortsNode(item)) {
                    node.splice(i, 1);
                    state.modified = true;
                  } else {
                    pruneDeep(item, depth + 1, state);
                  }
                }
              }
              return;
            }

            if (BLOCK_ADS) {
              for (let i = 0; i < AD_PLAYER_KEYS.length; i++) {
                const key = AD_PLAYER_KEYS[i];
                if (key in node) {
                  const val = node[key];
                  if (Array.isArray(val)) {
                    if (val.length > 0) {
                      state.ads += val.length;
                      node[key] = [];
                      state.modified = true;
                    }
                  } else if (val !== undefined) {
                    state.ads += 1;
                    delete node[key];
                    state.modified = true;
                  }
                }
              }

              for (let i = 0; i < AD_RENDERER_KEYS.length; i++) {
                const key = AD_RENDERER_KEYS[i];
                if (key in node) {
                  delete node[key];
                  state.ads += 1;
                  state.modified = true;
                }
              }
            }

            const keys = Object.keys(node);
            for (let i = 0; i < keys.length; i++) {
              const k = keys[i];
              if (SKIP_SUBTREE_KEYS[k]) continue;
              const child = node[k];
              if (child && typeof child === 'object') {
                pruneDeep(child, depth + 1, state);
              }
            }
          }

          function pruneObject(obj) {
            // Fast path when obj is clearly a standalone player response
            if (obj && !Array.isArray(obj) && ('streamingData' in obj || 'playabilityStatus' in obj) && !('contents' in obj)) {
              const modified = prunePlayerFast(obj);
              return { ads: 0, modified: modified };
            }
            const state = { ads: 0, modified: false };
            pruneDeep(obj, 0, state);
            if (state.ads > 0) {
              notifyBlocked(state.ads);
            }
            return state;
          }

          // 1. Intercept JSON.parse in-place (zero re-stringify)
          JSON.parse = function(text, reviver) {
            const result = origJSONParse.apply(this, arguments);
            if (typeof text === 'string' && textNeedsPrune(text) && result && typeof result === 'object') {
              try {
                pruneObject(result);
              } catch (_) {}
            }
            return result;
          };

          // 2. Intercept global YouTube initial objects
          function hookGlobalObject(propName, playerOnly) {
            let internalVal;
            try {
              if (propName in window) {
                internalVal = window[propName];
                if (internalVal && typeof internalVal === 'object') {
                  if (playerOnly) prunePlayerFast(internalVal);
                  else pruneObject(internalVal);
                }
              }
              Object.defineProperty(window, propName, {
                configurable: true,
                enumerable: true,
                get: function() { return internalVal; },
                set: function(newVal) {
                  if (newVal && typeof newVal === 'object') {
                    if (playerOnly) prunePlayerFast(newVal);
                    else pruneObject(newVal);
                  }
                  internalVal = newVal;
                }
              });
            } catch (_) {}
          }

          hookGlobalObject('ytInitialPlayerResponse', true);
          hookGlobalObject('ytInitialData', false);

          // 3. Classify URLs so video/audio chunks (googlevideo.com) bypass JS with ZERO overhead!
          // Returns: 0 = pass through untouched, 1 = player endpoint (O(1) prune), 2 = feed/watch JSON
          function classifyYouTubeDataUrl(url) {
            if (!url || typeof url !== 'string') return 0;
            if (url.indexOf('/youtubei/v1/player') !== -1) return 1;
            if (
              url.indexOf('/youtubei/v1/next') !== -1 ||
              url.indexOf('/youtubei/v1/browse') !== -1 ||
              url.indexOf('/youtubei/v1/search') !== -1 ||
              url.indexOf('/youtubei/v1/reel/') !== -1 ||
              url.indexOf('/watch?') !== -1 ||
              url.indexOf('/results?') !== -1
            ) {
              return 2;
            }
            return 0;
          }

          function isDirectAdUrl(url) {
            if (!BLOCK_ADS || !url || typeof url !== 'string') return false;
            return (
              url.indexOf('/youtubei/v1/player/ad_break') !== -1 ||
              url.indexOf('/get_midroll_info') !== -1 ||
              url.indexOf('/pagead/') !== -1 ||
              url.indexOf('/api/stats/ads') !== -1
            );
          }

          // Zero-copy fetch interceptor:
          // - Video chunks (googlevideo.com) & images bypass immediately with NO .then() wrapper.
          // - Ad-break URLs return instant 200 OK `{}` in 0ms (prevents YouTube retry delays).
          // - Player/feed JSON mutates the parsed object inside response.json() -> ZERO response.clone(), ZERO JSON.stringify()!
          const origFetch = window.fetch;
          if (typeof origFetch === 'function') {
            window.fetch = function(input, init) {
              const url = typeof input === 'string' ? input : (input && input.url ? input.url : '');

              if (isDirectAdUrl(url)) {
                notifyBlocked(1);
                return Promise.resolve(new Response('{}', {
                  status: 200,
                  headers: { 'Content-Type': 'application/json' }
                }));
              }

              const kind = classifyYouTubeDataUrl(url);
              if (kind === 0) {
                return origFetch.apply(this, arguments);
              }

              return origFetch.apply(this, arguments).then(function(response) {
                const contentType = response.headers.get('content-type') || '';
                if (contentType.indexOf('application/json') === -1) return response;

                const origJson = response.json;
                if (typeof origJson === 'function') {
                  try {
                    Object.defineProperty(response, 'json', {
                      configurable: true,
                      writable: true,
                      value: function() {
                        return origJson.apply(this, arguments).then(function(data) {
                          if (data && typeof data === 'object') {
                            if (kind === 1) prunePlayerFast(data);
                            else pruneObject(data);
                          }
                          return data;
                        });
                      }
                    });
                  } catch (_) {}
                }
                return response;
              });
            };
          }

          // Fast XHR interceptor: short-circuits ad-break endpoints immediately & prunes player/pbj responses.
          const origXHROpen = XMLHttpRequest.prototype.open;
          const origXHRSend = XMLHttpRequest.prototype.send;

          XMLHttpRequest.prototype.open = function(method, url) {
            this.__hmTubeUrl = typeof url === 'string' ? url : String(url || '');
            return origXHROpen.apply(this, arguments);
          };

          XMLHttpRequest.prototype.send = function() {
            const xhr = this;
            const url = xhr.__hmTubeUrl || '';

            if (isDirectAdUrl(url)) {
              notifyBlocked(1);
              setTimeout(function() {
                try {
                  Object.defineProperty(xhr, 'readyState', { configurable: true, value: 4 });
                  Object.defineProperty(xhr, 'status', { configurable: true, value: 200 });
                  Object.defineProperty(xhr, 'responseText', { configurable: true, value: '{}' });
                  Object.defineProperty(xhr, 'response', { configurable: true, value: '{}' });
                  xhr.dispatchEvent(new Event('readystatechange'));
                  xhr.dispatchEvent(new Event('load'));
                  xhr.dispatchEvent(new Event('loadend'));
                } catch (_) {}
              }, 0);
              return;
            }

            const kind = classifyYouTubeDataUrl(url);
            if (kind > 0) {
              xhr.addEventListener('readystatechange', function() {
                if (xhr.readyState === 4 && xhr.status === 200) {
                  try {
                    if (xhr.responseType === '' || xhr.responseType === 'text') {
                      const text = xhr.responseText;
                      if (textNeedsPrune(text)) {
                        const parsed = origJSONParse(text);
                        const modified = kind === 1 ? prunePlayerFast(parsed) : pruneObject(parsed).modified;
                        if (modified) {
                          const cleaned = JSON.stringify(parsed);
                          Object.defineProperty(xhr, 'responseText', { configurable: true, value: cleaned });
                          Object.defineProperty(xhr, 'response', { configurable: true, value: cleaned });
                        }
                      }
                    }
                  } catch (_) {}
                }
              });
            }
            return origXHRSend.apply(this, arguments);
          };
        })();
        """#
        .replacingOccurrences(of: "__BLOCK_ADS__", with: adBlockEnabled ? "true" : "false")
        .replacingOccurrences(of: "__HIDE_SHORTS__", with: hideShortsEnabled ? "true" : "false")
    }

    // MARK: - 3. Seamless Lock-Screen Background Audio, PiP & Sleep Timer Bridge (Document Start)

    static func mediaControllerJS(
        backgroundAudioEnabled: Bool,
        pipEnabled: Bool,
        autoDismissContinueWatching: Bool
    ) -> String {
        return #"""
        (function() {
          'use strict';
          if (window.__hmTubeMediaCtrlInstalled) return;
          window.__hmTubeMediaCtrlInstalled = true;

          const BG_AUDIO = __BG_AUDIO__;
          const PIP_ENABLED = __PIP_ENABLED__;
          const AUTO_DISMISS_IDLE = __AUTO_DISMISS__;

          let shouldBePlaying = false;
          let transitioningToBackground = false;
          let sleepStopped = false;
          let lastUserInteractionTime = 0;
          let fadeTimer = null;

          function postToNative(payload) {
            try {
              if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.hmTube) {
                window.webkit.messageHandlers.hmTube.postMessage(payload);
              }
            } catch (_) {}
          }

          // Track genuine user taps so iOS lock-screen automatic pauses are NEVER confused with user pauses.
          function markUserInteraction() {
            lastUserInteractionTime = Date.now();
          }
          document.addEventListener('touchstart', markUserInteraction, { capture: true, passive: true });
          document.addEventListener('pointerdown', markUserInteraction, { capture: true, passive: true });
          document.addEventListener('click', markUserInteraction, { capture: true, passive: true });

          // Spoof page visibility so YouTube never pauses playback when screen turns off.
          if (BG_AUDIO) {
            try {
              Object.defineProperty(document, 'hidden', {
                configurable: true,
                get: function() { return false; }
              });
              Object.defineProperty(document, 'webkitHidden', {
                configurable: true,
                get: function() { return false; }
              });
              Object.defineProperty(document, 'visibilityState', {
                configurable: true,
                get: function() { return 'visible'; }
              });
              Object.defineProperty(document, 'webkitVisibilityState', {
                configurable: true,
                get: function() { return 'visible'; }
              });
            } catch (_) {}

            const BLOCKED_EVENTS = {
              visibilitychange: true,
              webkitvisibilitychange: true,
              pagehide: true,
              freeze: true
            };

            function wrapAddEventListener(target) {
              if (!target || !target.addEventListener) return;
              const origAdd = target.addEventListener;
              target.addEventListener = function(type, listener, options) {
                if (BLOCKED_EVENTS[type]) return;
                return origAdd.call(this, type, listener, options);
              };
            }

            wrapAddEventListener(document);
            wrapAddEventListener(window);
          }

          function getActiveVideo() {
            const videos = document.querySelectorAll('video');
            for (let i = 0; i < videos.length; i++) {
              if (videos[i].readyState >= 1 || !videos[i].paused) return videos[i];
            }
            return videos[0] || null;
          }

          function isPlayerShowingAd() {
            const player = document.querySelector('#movie_player, .html5-video-player');
            return !!(player && (player.classList.contains('ad-showing') || player.classList.contains('ad-interrupting')));
          }

          function tryResumeVideo(video) {
            const v = video || getActiveVideo();
            if (!v || v.ended) return false;
            try { v.play().catch(function() {}); } catch (_) {}
            try {
              const player = document.getElementById('movie_player');
              if (player && typeof player.playVideo === 'function' && v.paused) {
                player.playVideo();
              }
            } catch (_) {}
            return true;
          }

          function configurePiPForVideo(v) {
            if (!PIP_ENABLED || !v) return;
            if (v.hasAttribute('disablepictureinpicture')) {
              v.removeAttribute('disablepictureinpicture');
            }
            try { v.disablePictureInPicture = false; } catch (_) {}

            if (!v.__hmTubePiPBound) {
              v.__hmTubePiPBound = true;
              v.addEventListener('webkitpresentationmodechanged', function() {
                postToNative({
                  type: 'pipStatus',
                  active: v.webkitPresentationMode === 'picture-in-picture',
                  message: ''
                });
              });
            }
          }

          function attachVideoListeners(video) {
            if (!video) return;
            configurePiPForVideo(video);
            if (video.__hmTubeTracked) return;
            video.__hmTubeTracked = true;

            video.addEventListener('play', function() {
              sleepStopped = false;
              shouldBePlaying = true;
              configurePiPForVideo(video);
              postToNative({ type: 'playbackState', playing: true });
            });

            video.addEventListener('playing', function() {
              sleepStopped = false;
              shouldBePlaying = true;
              postToNative({ type: 'playbackState', playing: true });
            });

            video.addEventListener('pause', function() {
              if (sleepStopped || video.ended) {
                shouldBePlaying = false;
                postToNative({ type: 'playbackState', playing: false });
                return;
              }

              const inBgOrTransition = !!(window.__hmTubeInBackground || transitioningToBackground);
              const recentUserTap = (Date.now() - lastUserInteractionTime) < 1200;

              if (BG_AUDIO && shouldBePlaying && (inBgOrTransition || !recentUserTap)) {
                // Automatic pause caused by locking screen / backgrounding — immediately resume!
                tryResumeVideo(video);
                setTimeout(function() {
                  if (!sleepStopped && shouldBePlaying && video.paused && !video.ended) {
                    tryResumeVideo(video);
                  }
                }, 120);
                return;
              }

              // Genuine user pause
              shouldBePlaying = false;
              postToNative({ type: 'playbackState', playing: false });
            });

            video.addEventListener('ended', function() {
              shouldBePlaying = false;
              postToNative({ type: 'playbackState', playing: false });
              if (!isPlayerShowingAd()) {
                postToNative({ type: 'videoEnded' });
              }
            });
          }

          function scanVideos() {
            const videos = document.querySelectorAll('video');
            for (let i = 0; i < videos.length; i++) {
              attachVideoListeners(videos[i]);
            }
          }

          // Called on UIApplication.willResignActiveNotification (BEFORE WebKit auto-pauses video!)
          window.__hmTubeWillBackground = function() {
            if (!BG_AUDIO || sleepStopped) return false;
            transitioningToBackground = true;
            scanVideos();
            const video = getActiveVideo();
            if (!video) return shouldBePlaying;
            if (!video.paused && !video.ended) {
              shouldBePlaying = true;
            }
            return shouldBePlaying;
          };

          // Called repeatedly by Swift's native RunLoop timer across the lock-screen transition.
          // Returns: "playing" (done), "resuming" (keep trying), or "stopped" (user paused / no media).
          window.__hmTubeEnsureBackgroundPlay = function() {
            if (!BG_AUDIO || sleepStopped || !shouldBePlaying) return 'stopped';
            window.__hmTubeInBackground = true;
            transitioningToBackground = true;
            scanVideos();
            const video = getActiveVideo();
            if (!video || video.ended) return 'stopped';
            if (!video.paused) {
              return 'playing';
            }
            tryResumeVideo(video);
            return 'resuming';
          };

          window.__hmTubeHandleForeground = function() {
            window.__hmTubeInBackground = false;
            transitioningToBackground = false;
          };

          window.__hmTubeResumePlayback = function() {
            if (sleepStopped) return;
            const video = getActiveVideo();
            if (video && shouldBePlaying && video.paused && !video.ended) {
              tryResumeVideo(video);
            }
          };

          window.__hmTubeRemotePlay = function() {
            sleepStopped = false;
            shouldBePlaying = true;
            const video = getActiveVideo();
            if (video) {
              try { video.volume = 1; } catch (_) {}
              tryResumeVideo(video);
            }
            postToNative({ type: 'playbackState', playing: true });
          };

          window.__hmTubeRemotePause = function() {
            shouldBePlaying = false;
            lastUserInteractionTime = Date.now();
            const video = getActiveVideo();
            if (video) {
              try { video.pause(); } catch (_) {}
            }
            postToNative({ type: 'playbackState', playing: false });
          };

          window.__hmTubeTogglePlayPause = function() {
            const video = getActiveVideo();
            if (!video) return;
            if (video.paused) {
              window.__hmTubeRemotePlay();
            } else {
              window.__hmTubeRemotePause();
            }
          };

          // Picture-in-Picture toggle
          window.__hmTubeTogglePiP = function() {
            scanVideos();
            const videos = Array.prototype.slice.call(document.querySelectorAll('video'));
            const video = videos.find(function(v) { return v.readyState >= 1 && (v.videoWidth > 0 || !v.paused); }) || videos[0];

            if (!video || video.readyState < 1) {
              postToNative({
                type: 'pipStatus',
                active: false,
                message: 'Hãy mở và phát một video trước khi bật cửa sổ nổi (PiP).'
              });
              return;
            }

            try {
              if (typeof video.webkitSupportsPresentationMode === 'function' &&
                  video.webkitSupportsPresentationMode('picture-in-picture')) {
                const nextMode = video.webkitPresentationMode === 'picture-in-picture' ? 'inline' : 'picture-in-picture';
                video.webkitSetPresentationMode(nextMode);
                postToNative({ type: 'pipStatus', active: nextMode === 'picture-in-picture', message: '' });
                return;
              }

              if (document.pictureInPictureElement) {
                document.exitPictureInPicture().then(function() {
                  postToNative({ type: 'pipStatus', active: false, message: '' });
                }).catch(function() {});
              } else if (typeof video.requestPictureInPicture === 'function') {
                video.requestPictureInPicture().then(function() {
                  postToNative({ type: 'pipStatus', active: true, message: '' });
                }).catch(function() {
                  postToNative({ type: 'pipStatus', active: false, message: 'Không thể bật cửa sổ nổi cho video này lúc này.' });
                });
              } else {
                postToNative({ type: 'pipStatus', active: false, message: 'Trình phát hiện tại chưa sẵn sàng cho cửa sổ nổi.' });
              }
            } catch (_) {
              postToNative({ type: 'pipStatus', active: false, message: 'Hãy phát video trong giây lát rồi thử bật cửa sổ nổi lại.' });
            }
          };

          // Sleep Timer hooks: gentle fade-out & hard stop
          window.__hmTubeFadeOutAudio = function(durationMs) {
            if (fadeTimer) {
              clearInterval(fadeTimer);
              fadeTimer = null;
            }
            const video = getActiveVideo();
            if (!video || video.paused) return;

            const startVol = typeof video.volume === 'number' ? video.volume : 1;
            const steps = 20;
            const stepMs = Math.max(50, Math.floor((durationMs || 4500) / steps));
            let currentStep = 0;

            fadeTimer = setInterval(function() {
              currentStep += 1;
              const ratio = Math.max(0.02, 1 - currentStep / steps);
              try { video.volume = Math.max(0.02, startVol * ratio); } catch (_) {}
              if (currentStep >= steps) {
                clearInterval(fadeTimer);
                fadeTimer = null;
              }
            }, stepMs);
          };

          window.__hmTubeRestoreVolume = function() {
            if (fadeTimer) {
              clearInterval(fadeTimer);
              fadeTimer = null;
            }
            const videos = document.querySelectorAll('video');
            for (let i = 0; i < videos.length; i++) {
              try { videos[i].volume = 1; } catch (_) {}
            }
          };

          window.__hmTubeSleepStop = function() {
            sleepStopped = true;
            shouldBePlaying = false;
            transitioningToBackground = false;
            lastUserInteractionTime = Date.now();
            if (fadeTimer) {
              clearInterval(fadeTimer);
              fadeTimer = null;
            }

            const videos = document.querySelectorAll('video');
            for (let i = 0; i < videos.length; i++) {
              const v = videos[i];
              try {
                if (typeof v.webkitPresentationMode === 'string' && v.webkitPresentationMode === 'picture-in-picture') {
                  v.webkitSetPresentationMode('inline');
                }
              } catch (_) {}
              try { v.pause(); } catch (_) {}
              try { v.volume = 1; } catch (_) {}
            }

            try {
              if (document.pictureInPictureElement) {
                document.exitPictureInPicture().catch(function() {});
              }
            } catch (_) {}

            postToNative({ type: 'playbackState', playing: false });
            postToNative({ type: 'pipStatus', active: false, message: '' });
          };

          // Lightweight maintenance check (2.5s) — uses textContent (no forced layout).
          setInterval(function() {
            scanVideos();

            if (BG_AUDIO && AUTO_DISMISS_IDLE && !sleepStopped) {
              const dialog = document.querySelector('ytm-confirm-dialog-renderer, yt-confirm-dialog-renderer, .yt-spec-dialog-layout');
              if (dialog) {
                const dialogText = dialog.textContent || '';
                if (/continue watching|tiếp tục xem/i.test(dialogText)) {
                  const confirmBtn = dialog.querySelector('#confirm-button button, button[aria-label="Yes"], button[aria-label="Có"], button');
                  if (confirmBtn) {
                    confirmBtn.click();
                    const video = getActiveVideo();
                    if (video && video.paused) {
                      tryResumeVideo(video);
                    }
                  }
                }
              }
            }
          }, 2500);
        })();
        """#
        .replacingOccurrences(of: "__BG_AUDIO__", with: backgroundAudioEnabled ? "true" : "false")
        .replacingOccurrences(of: "__PIP_ENABLED__", with: pipEnabled ? "true" : "false")
        .replacingOccurrences(of: "__AUTO_DISMISS__", with: autoDismissContinueWatching ? "true" : "false")
    }

    // MARK: - 4. Brand Header Replacer, Targeted Fallback Ad Guard, Shorts Sweeper & SponsorBlock (Document End)

    static func runtimeEnhancerJS(
        adBlockEnabled: Bool,
        hideShortsEnabled: Bool,
        sponsorBlockEnabled: Bool
    ) -> String {
        return #"""
        (function() {
          'use strict';
          if (window.__hmTubeRuntimeInstalled) return;
          window.__hmTubeRuntimeInstalled = true;

          const BRAND_NAME = "Hùng Mạnh's Tube";
          const BLOCK_ADS = __BLOCK_ADS__;
          const HIDE_SHORTS = __HIDE_SHORTS__;
          const SPONSOR_BLOCK = __SPONSOR_BLOCK__;

          let observedPlayer = null;
          let playerClassObserver = null;
          let boundVideo = null;
          let wasMutedBeforeAd = null;
          let lastSkipTimestamp = 0;

          let currentVideoId = null;
          let activeSegments = [];
          let skippedUUIDs = {};

          const CATEGORY_LABELS = {
            sponsor: 'đoạn tài trợ',
            selfpromo: 'tự quảng cáo',
            interaction: 'kêu gọi thích/đăng ký',
            intro: 'đoạn mở đầu',
            outro: 'đoạn kết'
          };

          const SKIP_SELECTORS = [
            '.ytp-skip-ad-button',
            '.ytp-ad-skip-button',
            '.ytp-ad-skip-button-modern',
            '.ytp-ad-skip-button-slot button',
            '.ytp-ad-overlay-close-button'
          ];

          function postToNative(payload) {
            try {
              if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.hmTube) {
                window.webkit.messageHandlers.hmTube.postMessage(payload);
              }
            } catch (_) {}
          }

          // Replace visible YouTube logo/header/search labels with "Hùng Mạnh's Tube"
          function applyCustomBranding() {
            if (document.title && /youtube/i.test(document.title)) {
              document.title = document.title.replace(/\bYouTube\b/gi, BRAND_NAME);
            }

            const logoHosts = document.querySelectorAll('ytm-home-logo, a.mobile-topbar-header-endpoint, ytd-topbar-logo-renderer a#logo');
            for (let i = 0; i < logoHosts.length; i++) {
              const host = logoHosts[i];
              // Avoid double-branding if parent ytm-home-logo already wraps a.mobile-topbar-header-endpoint
              if (host.tagName.toLowerCase() === 'a' && host.closest('ytm-home-logo')) {
                host.setAttribute('data-hmtube-branded', '1');
                continue;
              }
              if (host.getAttribute('data-hmtube-branded') === '1' && host.querySelector('.hmtube-brand-wrap')) {
                continue;
              }
              host.setAttribute('data-hmtube-branded', '1');
              host.setAttribute('aria-label', BRAND_NAME);
              host.setAttribute('title', BRAND_NAME);

              const targetContainer = (host.tagName.toLowerCase() === 'a' ? host : (host.querySelector('a, button') || host));
              targetContainer.setAttribute('data-hmtube-branded', '1');
              if (!targetContainer.querySelector('.hmtube-brand-wrap')) {
                const wrap = document.createElement('span');
                wrap.className = 'hmtube-brand-wrap';
                const icon = document.createElement('span');
                icon.className = 'hmtube-brand-icon';
                const label = document.createElement('span');
                label.className = 'hmtube-brand-text';
                label.textContent = BRAND_NAME;
                wrap.appendChild(icon);
                wrap.appendChild(label);
                targetContainer.appendChild(wrap);
              }
            }

            // Replace topbar page title if it explicitly reads "YouTube"
            const topbarTitles = document.querySelectorAll('ytm-mobile-topbar-renderer .mobile-topbar-title, ytm-mobile-topbar-renderer h1');
            for (let i = 0; i < topbarTitles.length; i++) {
              const el = topbarTitles[i];
              const txt = (el.textContent || '').trim();
              if (/^youtube$/i.test(txt)) {
                el.textContent = BRAND_NAME;
              }
            }

            // Replace search input placeholder mentioning YouTube (Mobile + Desktop)
            const searchInputs = document.querySelectorAll('input[type="search"], input.searchbox-input, input[name="search_query"], input#search');
            for (let i = 0; i < searchInputs.length; i++) {
              const inp = searchInputs[i];
              if (inp.placeholder && /youtube/i.test(inp.placeholder)) {
                inp.placeholder = inp.placeholder.replace(/\bYouTube\b/gi, BRAND_NAME);
              }
            }
          }

          function notifyAdSkipped() {
            const now = Date.now();
            if (now - lastSkipTimestamp < 1500) return;
            lastSkipTimestamp = now;
            postToNative({ type: 'adBlocked', count: 1 });
          }

          function handleAdState() {
            if (!BLOCK_ADS) return;
            const player = observedPlayer || document.querySelector('#movie_player, .html5-video-player');
            if (!player) return;

            const isAd = player.classList.contains('ad-showing') || player.classList.contains('ad-interrupting');
            const video = player.querySelector('video');

            if (isAd) {
              if (video) {
                if (wasMutedBeforeAd === null) {
                  wasMutedBeforeAd = video.muted;
                }
                video.muted = true;
                try { video.playbackRate = 16; } catch (_) {}
                if (Number.isFinite(video.duration) && video.duration > 0 && video.currentTime < video.duration - 0.1) {
                  try { video.currentTime = video.duration; } catch (_) {}
                }
              }

              for (let i = 0; i < SKIP_SELECTORS.length; i++) {
                const btn = document.querySelector(SKIP_SELECTORS[i]);
                if (btn && !btn.disabled) {
                  btn.click();
                  notifyAdSkipped();
                  break;
                }
              }
            } else if (wasMutedBeforeAd !== null && video) {
              video.muted = wasMutedBeforeAd;
              wasMutedBeforeAd = null;
              if (video.playbackRate > 2) {
                try { video.playbackRate = 1; } catch (_) {}
              }
            }
          }

          function showSponsorToast(text) {
            let toast = document.getElementById('hmtube-sb-toast');
            if (!toast) {
              toast = document.createElement('div');
              toast.id = 'hmtube-sb-toast';
              toast.style.cssText = [
                'position:fixed',
                'left:50%',
                'bottom:72px',
                'transform:translateX(-50%)',
                'background:rgba(20,20,24,0.92)',
                'color:#fff',
                'padding:8px 14px',
                'border-radius:999px',
                'font-family:-apple-system,BlinkMacSystemFont,sans-serif',
                'font-size:13px',
                'font-weight:600',
                'z-index:2147483647',
                'pointer-events:none',
                'box-shadow:0 4px 16px rgba(0,0,0,0.45)',
                'border:1px solid rgba(46,204,113,0.55)',
                'transition:opacity 0.25s ease'
              ].join(';');
              (document.body || document.documentElement).appendChild(toast);
            }
            toast.textContent = text;
            toast.style.opacity = '1';
            clearTimeout(toast.__hideTimer);
            toast.__hideTimer = setTimeout(function() {
              toast.style.opacity = '0';
            }, 2600);
          }

          function checkSponsorSegments(video) {
            if (!SPONSOR_BLOCK || !currentVideoId || !activeSegments.length) return;
            if (observedPlayer && (observedPlayer.classList.contains('ad-showing') || observedPlayer.classList.contains('ad-interrupting'))) {
              return;
            }
            const v = video || boundVideo || document.querySelector('video');
            if (!v || v.paused || !Number.isFinite(v.currentTime)) return;

            const now = v.currentTime;
            for (let i = 0; i < activeSegments.length; i++) {
              const seg = activeSegments[i];
              if (skippedUUIDs[seg.uuid]) continue;
              if (now >= seg.start && now < seg.end - 0.35) {
                skippedUUIDs[seg.uuid] = true;
                v.currentTime = seg.end;
                const label = CATEGORY_LABELS[seg.category] || 'đoạn tài trợ';
                showSponsorToast('Đã tự tua qua ' + label);
                postToNative({ type: 'sponsorSkipped', category: seg.category || 'sponsor' });
                break;
              }
            }
          }

          function bindPlayerAndVideo() {
            const player = document.querySelector('#movie_player, .html5-video-player');
            if (player && player !== observedPlayer) {
              if (playerClassObserver) {
                playerClassObserver.disconnect();
              }
              observedPlayer = player;
              if (BLOCK_ADS) {
                playerClassObserver = new MutationObserver(handleAdState);
                playerClassObserver.observe(player, {
                  attributes: true,
                  attributeFilter: ['class']
                });
                handleAdState();
              }
            }

            const video = (player && player.querySelector('video')) || document.querySelector('video');
            if (video && video !== boundVideo) {
              boundVideo = video;
              if (BLOCK_ADS) {
                video.addEventListener('loadedmetadata', handleAdState);
                video.addEventListener('durationchange', handleAdState);
                video.addEventListener('play', handleAdState);
              }
              if (SPONSOR_BLOCK) {
                video.addEventListener('timeupdate', function() {
                  checkSponsorSegments(video);
                });
              }
            }
          }

          let shortsSweepScheduled = false;
          function scheduleShortsSweep() {
            if (!HIDE_SHORTS || shortsSweepScheduled) return;
            shortsSweepScheduled = true;
            requestAnimationFrame(function() {
              shortsSweepScheduled = false;
              const pivotItems = document.querySelectorAll('ytm-pivot-bar-item-renderer');
              for (let i = 0; i < pivotItems.length; i++) {
                const item = pivotItems[i];
                if (item.style.display === 'none') continue;
                const text = (item.textContent || '').trim().toLowerCase();
                if (text === 'shorts' || item.querySelector('.pivot-shorts, a[href^="/shorts"]')) {
                  item.style.display = 'none';
                }
              }
              const shelves = document.querySelectorAll('ytm-reel-shelf-renderer, grid-shelf-view-model');
              for (let i = 0; i < shelves.length; i++) {
                const shelf = shelves[i];
                if (shelf.style.display === 'none') continue;
                if (shelf.tagName.toLowerCase() === 'ytm-reel-shelf-renderer' ||
                    shelf.querySelector('a[href^="/shorts"]')) {
                  shelf.style.display = 'none';
                }
              }
            });
          }

          function extractVideoId() {
            try {
              const url = new URL(window.location.href);
              if (url.pathname === '/watch') {
                return url.searchParams.get('v');
              }
            } catch (_) {}
            return null;
          }

          function onRouteChanged() {
            applyCustomBranding();
            bindPlayerAndVideo();
            scheduleShortsSweep();

            if (!SPONSOR_BLOCK) return;
            const vid = extractVideoId();
            if (vid !== currentVideoId) {
              currentVideoId = vid;
              activeSegments = [];
              skippedUUIDs = {};
              if (vid) {
                postToNative({ type: 'videoChanged', videoId: vid });
              }
            }
          }

          window.__hmTubeSetSponsorSegments = function(videoId, segments) {
            if (videoId !== currentVideoId) return;
            activeSegments = Array.isArray(segments) ? segments : [];
            skippedUUIDs = {};
          };

          const origPushState = history.pushState;
          const origReplaceState = history.replaceState;
          history.pushState = function() {
            const ret = origPushState.apply(this, arguments);
            setTimeout(onRouteChanged, 50);
            return ret;
          };
          history.replaceState = function() {
            const ret = origReplaceState.apply(this, arguments);
            setTimeout(onRouteChanged, 50);
            return ret;
          };

          window.addEventListener('popstate', onRouteChanged);
          window.addEventListener('yt-navigate-finish', onRouteChanged);
          window.addEventListener('yt-page-data-updated', onRouteChanged);

          onRouteChanged();
          setInterval(function() {
            applyCustomBranding();
            bindPlayerAndVideo();
            if (BLOCK_ADS && observedPlayer &&
                (observedPlayer.classList.contains('ad-showing') || observedPlayer.classList.contains('ad-interrupting'))) {
              handleAdState();
            }
          }, 2000);
        })();
        """#
        .replacingOccurrences(of: "__BLOCK_ADS__", with: adBlockEnabled ? "true" : "false")
        .replacingOccurrences(of: "__HIDE_SHORTS__", with: hideShortsEnabled ? "true" : "false")
        .replacingOccurrences(of: "__SPONSOR_BLOCK__", with: sponsorBlockEnabled ? "true" : "false")
    }
}
