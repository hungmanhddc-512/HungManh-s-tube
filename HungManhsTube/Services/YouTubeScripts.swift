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

        if config.adBlockEnabled {
            scripts.append(
                WKUserScript(
                    source: adBlockEndJS,
                    injectionTime: .atDocumentEnd,
                    forMainFrameOnly: true
                )
            )
        }

        if config.backgroundAudioEnabled {
            scripts.append(
                WKUserScript(
                    source: backgroundAudioJS(autoDismissContinueWatching: config.autoDismissContinueWatching),
                    injectionTime: .atDocumentStart,
                    forMainFrameOnly: false
                )
            )
        }

        if config.pipEnabled {
            scripts.append(
                WKUserScript(
                    source: pipJS,
                    injectionTime: .atDocumentEnd,
                    forMainFrameOnly: true
                )
            )
        }

        if config.hideShortsEnabled {
            scripts.append(
                WKUserScript(
                    source: hideShortsEndJS,
                    injectionTime: .atDocumentEnd,
                    forMainFrameOnly: true
                )
            )
        }

        if config.sponsorBlockEnabled {
            scripts.append(
                WKUserScript(
                    source: sponsorBlockEndJS,
                    injectionTime: .atDocumentEnd,
                    forMainFrameOnly: true
                )
            )
        }

        return scripts
    }

    // MARK: - 1. Ad & Shorts Payload Pruner (Document Start)

    static func payloadPrunerJS(adBlockEnabled: Bool, hideShortsEnabled: Bool) -> String {
        return #"""
        (function() {
          'use strict';
          if (window.__hmTubePrunerInstalled) return;
          window.__hmTubePrunerInstalled = true;

          const BLOCK_ADS = __BLOCK_ADS__;
          const HIDE_SHORTS = __HIDE_SHORTS__;

          const AD_PLAYER_KEYS = [
            'adPlacements',
            'playerAds',
            'adSlots',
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
            'mastheadAdRenderer'
          ];

          const SHORTS_RENDERER_KEYS = [
            'reelShelfRenderer',
            'reelItemRenderer',
            'shortsLockupViewModel'
          ];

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

          function pruneDeep(node, depth) {
            if (!node || typeof node !== 'object' || depth > 14) return 0;
            let removedAds = 0;

            if (Array.isArray(node)) {
              for (let i = node.length - 1; i >= 0; i--) {
                const item = node[i];
                if (hasAdRenderer(item)) {
                  node.splice(i, 1);
                  removedAds += 1;
                } else if (isShortsNode(item)) {
                  node.splice(i, 1);
                } else {
                  removedAds += pruneDeep(item, depth + 1);
                }
              }
              return removedAds;
            }

            if (BLOCK_ADS) {
              for (let i = 0; i < AD_PLAYER_KEYS.length; i++) {
                const key = AD_PLAYER_KEYS[i];
                if (key in node) {
                  const val = node[key];
                  if (Array.isArray(val) && val.length > 0) {
                    removedAds += val.length;
                    node[key] = [];
                  } else if (val) {
                    removedAds += 1;
                    delete node[key];
                  }
                }
              }

              for (let i = 0; i < AD_RENDERER_KEYS.length; i++) {
                const key = AD_RENDERER_KEYS[i];
                if (key in node) {
                  delete node[key];
                  removedAds += 1;
                }
              }
            }

            const keys = Object.keys(node);
            for (let i = 0; i < keys.length; i++) {
              const k = keys[i];
              const child = node[k];
              if (child && typeof child === 'object') {
                removedAds += pruneDeep(child, depth + 1);
              }
            }
            return removedAds;
          }

          function hookGlobalObject(propName) {
            let internalVal;
            try {
              if (propName in window) {
                internalVal = window[propName];
                const removed = pruneDeep(internalVal, 0);
                notifyBlocked(removed);
              }
              Object.defineProperty(window, propName, {
                configurable: true,
                enumerable: true,
                get: function() { return internalVal; },
                set: function(newVal) {
                  if (newVal && typeof newVal === 'object') {
                    const removed = pruneDeep(newVal, 0);
                    notifyBlocked(removed);
                  }
                  internalVal = newVal;
                }
              });
            } catch (_) {}
          }

          hookGlobalObject('ytInitialPlayerResponse');
          hookGlobalObject('ytInitialData');

          function isYouTubeAPIUrl(url) {
            if (!url || typeof url !== 'string') return false;
            return (
              url.indexOf('/youtubei/v1/player') !== -1 ||
              url.indexOf('/youtubei/v1/next') !== -1 ||
              url.indexOf('/youtubei/v1/browse') !== -1 ||
              url.indexOf('/youtubei/v1/search') !== -1
            );
          }

          const origFetch = window.fetch;
          if (typeof origFetch === 'function') {
            window.fetch = function(input, init) {
              const url = typeof input === 'string' ? input : (input && input.url ? input.url : '');
              if (BLOCK_ADS && (url.indexOf('/youtubei/v1/player/ad_break') !== -1 || url.indexOf('/pagead/') !== -1)) {
                notifyBlocked(1);
                return Promise.resolve(new Response('{}', {
                  status: 200,
                  headers: { 'Content-Type': 'application/json' }
                }));
              }

              return origFetch.apply(this, arguments).then(function(response) {
                if (!isYouTubeAPIUrl(url)) return response;
                const contentType = response.headers.get('content-type') || '';
                if (contentType.indexOf('application/json') === -1) return response;

                const cloned = response.clone();
                return cloned.json().then(function(data) {
                  const removedAds = pruneDeep(data, 0);
                  if (removedAds > 0) {
                    notifyBlocked(removedAds);
                  }
                  const headers = new Headers(response.headers);
                  headers.delete('content-length');
                  return new Response(JSON.stringify(data), {
                    status: response.status,
                    statusText: response.statusText,
                    headers: headers
                  });
                }).catch(function() {
                  return response;
                });
              });
            };
          }

          const origXHROpen = XMLHttpRequest.prototype.open;
          const origXHRSend = XMLHttpRequest.prototype.send;

          XMLHttpRequest.prototype.open = function(method, url) {
            this.__hmTubeUrl = typeof url === 'string' ? url : String(url || '');
            return origXHROpen.apply(this, arguments);
          };

          XMLHttpRequest.prototype.send = function() {
            const xhr = this;
            const url = xhr.__hmTubeUrl || '';
            if (isYouTubeAPIUrl(url)) {
              xhr.addEventListener('readystatechange', function() {
                if (xhr.readyState === 4 && xhr.status === 200) {
                  try {
                    if (xhr.responseType === '' || xhr.responseType === 'text') {
                      const text = xhr.responseText;
                      if (text && (
                        (BLOCK_ADS && (text.indexOf('adPlacements') !== -1 || text.indexOf('playerAds') !== -1 || text.indexOf('adSlotRenderer') !== -1)) ||
                        (HIDE_SHORTS && (text.indexOf('reelShelfRenderer') !== -1 || text.indexOf('shortsLockupViewModel') !== -1))
                      )) {
                        const parsed = JSON.parse(text);
                        const removedAds = pruneDeep(parsed, 0);
                        if (removedAds > 0) {
                          notifyBlocked(removedAds);
                        }
                        const cleaned = JSON.stringify(parsed);
                        Object.defineProperty(xhr, 'responseText', { value: cleaned });
                        Object.defineProperty(xhr, 'response', { value: cleaned });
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

    // MARK: - 2. CSS Hider & Fallback Ad Skipper (Document End)

    static let adBlockEndJS: String = #"""
    (function() {
      'use strict';
      if (window.__hmTubeAdBlockEndInstalled) return;
      window.__hmTubeAdBlockEndInstalled = true;

      const css = `
        ytm-promoted-sparkles-web-renderer,
        ytm-promoted-video-renderer,
        ytm-in-feed-ad-layout-renderer,
        ytm-ad-slot-renderer,
        ad-slot-renderer,
        ytm-companion-ad-renderer,
        ytm-statement-banner-renderer,
        ytm-mealbar-promo-renderer,
        ytm-brand-video-singleton-renderer,
        ytd-ad-slot-renderer,
        #masthead-ad,
        .ad-container,
        .ytp-ad-overlay-container,
        .ytp-ad-message-container,
        .ytp-ad-action-interstitial {
          display: none !important;
          height: 0 !important;
          min-height: 0 !important;
          margin: 0 !important;
          padding: 0 !important;
        }
      `;

      const style = document.createElement('style');
      style.id = 'hmtube-adblock-style';
      style.textContent = css;
      (document.head || document.documentElement).appendChild(style);

      let wasMutedBeforeAd = null;
      let lastSkipTimestamp = 0;

      function notifySkipped() {
        const now = Date.now();
        if (now - lastSkipTimestamp < 1500) return;
        lastSkipTimestamp = now;
        try {
          if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.hmTube) {
            window.webkit.messageHandlers.hmTube.postMessage({
              type: 'adBlocked',
              count: 1
            });
          }
        } catch (_) {}
      }

      function checkAndSkipFallbackAd() {
        const player = document.querySelector('#movie_player, .html5-video-player');
        if (!player) return;

        const isAdShowing = player.classList.contains('ad-showing') || player.classList.contains('ad-interrupting');
        const video = player.querySelector('video');

        if (isAdShowing) {
          if (video) {
            if (wasMutedBeforeAd === null) {
              wasMutedBeforeAd = video.muted;
            }
            video.muted = true;
            if (Number.isFinite(video.duration) && video.duration > 0 && video.currentTime < video.duration - 0.1) {
              video.currentTime = video.duration;
            }
          }

          const skipSelectors = [
            '.ytp-skip-ad-button',
            '.ytp-ad-skip-button',
            '.ytp-ad-skip-button-modern',
            '.ytp-ad-overlay-close-button'
          ];
          for (let i = 0; i < skipSelectors.length; i++) {
            const btn = document.querySelector(skipSelectors[i]);
            if (btn && btn.offsetParent !== null) {
              btn.click();
              notifySkipped();
              break;
            }
          }
        } else if (wasMutedBeforeAd !== null && video) {
          video.muted = wasMutedBeforeAd;
          wasMutedBeforeAd = null;
        }
      }

      const observer = new MutationObserver(checkAndSkipFallbackAd);
      if (document.body) {
        observer.observe(document.body, {
          childList: true,
          subtree: true,
          attributes: true,
          attributeFilter: ['class']
        });
      }
      setInterval(checkAndSkipFallbackAd, 500);
    })();
    """#

    // MARK: - 3. Background Audio Keeper (Document Start)

    static func backgroundAudioJS(autoDismissContinueWatching: Bool) -> String {
        let autoDismissFlag = autoDismissContinueWatching ? "true" : "false"
        return #"""
        (function() {
          'use strict';
          if (window.__hmTubeBgAudioInstalled) return;
          window.__hmTubeBgAudioInstalled = true;

          const AUTO_DISMISS_IDLE = __AUTO_DISMISS__;
          let shouldBePlaying = false;
          let lastUserPauseTime = 0;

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
              if (BLOCKED_EVENTS[type]) {
                return;
              }
              return origAdd.call(this, type, listener, options);
            };
          }

          wrapAddEventListener(document);
          wrapAddEventListener(window);

          function attachVideoListeners(video) {
            if (!video || video.__hmTubeTracked) return;
            video.__hmTubeTracked = true;

            video.addEventListener('play', function() {
              shouldBePlaying = true;
            });

            video.addEventListener('playing', function() {
              shouldBePlaying = true;
            });

            video.addEventListener('pause', function() {
              if (window.__hmTubeInBackground && shouldBePlaying) {
                setTimeout(function() {
                  if (video.paused && shouldBePlaying) {
                    video.play().catch(function() {});
                  }
                }, 80);
              } else {
                lastUserPauseTime = Date.now();
                shouldBePlaying = false;
              }
            });

            video.addEventListener('ended', function() {
              shouldBePlaying = false;
            });
          }

          function scanVideos() {
            const videos = document.querySelectorAll('video');
            for (let i = 0; i < videos.length; i++) {
              attachVideoListeners(videos[i]);
            }
          }

          window.__hmTubeHandleBackground = function() {
            window.__hmTubeInBackground = true;
            scanVideos();
            const video = document.querySelector('video');
            if (!video) return;

            const wasPlaying = !video.paused || shouldBePlaying;
            if (wasPlaying) {
              shouldBePlaying = true;
              [50, 200, 500].forEach(function(delay) {
                setTimeout(function() {
                  if (shouldBePlaying && video.paused && Date.now() - lastUserPauseTime > 1000) {
                    video.play().catch(function() {});
                  }
                }, delay);
              });
            }
          };

          window.__hmTubeHandleForeground = function() {
            window.__hmTubeInBackground = false;
          };

          window.__hmTubeResumePlayback = function() {
            const video = document.querySelector('video');
            if (video && shouldBePlaying && video.paused) {
              video.play().catch(function() {});
            }
          };

          window.__hmTubeTogglePlayPause = function() {
            const video = document.querySelector('video');
            if (!video) return;
            if (video.paused) {
              shouldBePlaying = true;
              video.play().catch(function() {});
            } else {
              shouldBePlaying = false;
              lastUserPauseTime = Date.now();
              video.pause();
            }
          };

          setInterval(function() {
            scanVideos();

            if (AUTO_DISMISS_IDLE) {
              const confirmBtn = document.querySelector(
                'ytm-confirm-dialog-renderer button, yt-confirm-dialog-renderer #confirm-button button, .yt-spec-dialog-layout button[aria-label="Yes"]'
              );
              if (confirmBtn && confirmBtn.offsetParent !== null) {
                const dialogText = (confirmBtn.closest('ytm-confirm-dialog-renderer, yt-confirm-dialog-renderer, .yt-spec-dialog-layout') || {}).innerText || '';
                if (/continue watching|tiếp tục xem/i.test(dialogText)) {
                  confirmBtn.click();
                  const video = document.querySelector('video');
                  if (video && video.paused) {
                    video.play().catch(function() {});
                  }
                }
              }
            }
          }, 1500);
        })();
        """#.replacingOccurrences(of: "__AUTO_DISMISS__", with: autoDismissFlag)
    }

    // MARK: - 4. Picture-in-Picture (PiP) Support (Document End)

    static let pipJS: String = #"""
    (function() {
      'use strict';
      if (window.__hmTubePiPInstalled) return;
      window.__hmTubePiPInstalled = true;

      function postPiPStatus(active, message) {
        try {
          if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.hmTube) {
            window.webkit.messageHandlers.hmTube.postMessage({
              type: 'pipStatus',
              active: !!active,
              message: message || ''
            });
          }
        } catch (_) {}
      }

      function enablePiPOnVideos() {
        const videos = document.querySelectorAll('video');
        for (let i = 0; i < videos.length; i++) {
          const v = videos[i];
          if (v.hasAttribute('disablepictureinpicture')) {
            v.removeAttribute('disablepictureinpicture');
          }
          try { v.disablePictureInPicture = false; } catch (_) {}

          if (!v.__hmTubePiPBound) {
            v.__hmTubePiPBound = true;
            v.addEventListener('webkitpresentationmodechanged', function() {
              postPiPStatus(v.webkitPresentationMode === 'picture-in-picture', '');
            });
          }
        }
      }

      window.__hmTubeTogglePiP = function() {
        enablePiPOnVideos();
        const videos = Array.prototype.slice.call(document.querySelectorAll('video'));
        const video = videos.find(function(v) { return v.readyState >= 1 && (v.videoWidth > 0 || !v.paused); }) || videos[0];

        if (!video || video.readyState < 1) {
          postPiPStatus(false, 'Hãy mở và phát một video trước khi bật cửa sổ nổi (PiP).');
          return;
        }

        try {
          if (typeof video.webkitSupportsPresentationMode === 'function' &&
              video.webkitSupportsPresentationMode('picture-in-picture')) {
            const nextMode = video.webkitPresentationMode === 'picture-in-picture' ? 'inline' : 'picture-in-picture';
            video.webkitSetPresentationMode(nextMode);
            postPiPStatus(nextMode === 'picture-in-picture', '');
            return;
          }

          if (document.pictureInPictureElement) {
            document.exitPictureInPicture().then(function() {
              postPiPStatus(false, '');
            }).catch(function() {});
          } else if (typeof video.requestPictureInPicture === 'function') {
            video.requestPictureInPicture().then(function() {
              postPiPStatus(true, '');
            }).catch(function() {
              postPiPStatus(false, 'Không thể bật PiP cho video này lúc này.');
            });
          } else {
            postPiPStatus(false, 'Trình phát hiện tại chưa sẵn sàng cho PiP.');
          }
        } catch (_) {
          postPiPStatus(false, 'Hãy phát video trong giây lát rồi thử bật PiP lại.');
        }
      };

      enablePiPOnVideos();
      setInterval(enablePiPOnVideos, 1500);
    })();
    """#

    // MARK: - 5. Hide YouTube Shorts (Document End)

    static let hideShortsEndJS: String = #"""
    (function() {
      'use strict';
      if (window.__hmTubeHideShortsInstalled) return;
      window.__hmTubeHideShortsInstalled = true;

      const css = `
        ytm-reel-shelf-renderer,
        ytm-shorts-lockup-view-model,
        ytm-shorts-lockup-view-model-v2,
        ytm-pivot-bar-item-renderer:has(.pivot-shorts),
        ytm-pivot-bar-item-renderer:has(a[href^="/shorts"]),
        ytm-rich-section-renderer:has(ytm-reel-shelf-renderer),
        ytm-rich-section-renderer:has(ytm-shorts-lockup-view-model),
        ytm-rich-section-renderer:has(ytm-shorts-lockup-view-model-v2),
        grid-shelf-view-model:has(ytm-shorts-lockup-view-model),
        grid-shelf-view-model:has(ytm-shorts-lockup-view-model-v2) {
          display: none !important;
          height: 0 !important;
          margin: 0 !important;
          padding: 0 !important;
        }
      `;

      const style = document.createElement('style');
      style.id = 'hmtube-hide-shorts-style';
      style.textContent = css;
      (document.head || document.documentElement).appendChild(style);

      function hideShortsDOM() {
        const pivotItems = document.querySelectorAll('ytm-pivot-bar-item-renderer');
        for (let i = 0; i < pivotItems.length; i++) {
          const item = pivotItems[i];
          const text = (item.innerText || '').trim().toLowerCase();
          if (text === 'shorts' || item.querySelector('.pivot-shorts, a[href^="/shorts"]')) {
            item.style.display = 'none';
          }
        }

        const shelves = document.querySelectorAll('ytm-reel-shelf-renderer, grid-shelf-view-model');
        for (let i = 0; i < shelves.length; i++) {
          const shelf = shelves[i];
          const text = (shelf.innerText || '').toLowerCase();
          if (shelf.tagName.toLowerCase() === 'ytm-reel-shelf-renderer' ||
              shelf.querySelector('a[href^="/shorts"]') ||
              text.indexOf('shorts') === 0) {
            shelf.style.display = 'none';
          }
        }
      }

      const observer = new MutationObserver(hideShortsDOM);
      if (document.body) {
        observer.observe(document.body, { childList: true, subtree: true });
      }
      hideShortsDOM();
    })();
    """#

    // MARK: - 6. SponsorBlock Integration (Document End)

    static let sponsorBlockEndJS: String = #"""
    (function() {
      'use strict';
      if (window.__hmTubeSponsorBlockInstalled) return;
      window.__hmTubeSponsorBlockInstalled = true;

      let currentVideoId = null;
      let activeSegments = [];
      let skippedUUIDs = {};

      const CATEGORY_LABELS = {
        sponsor: 'đoạn tài trợ',
        selfpromo: 'tự quảng cáo',
        interaction: 'kêu gọi like/đăng ký',
        intro: 'đoạn mở đầu',
        outro: 'đoạn kết'
      };

      function extractVideoId() {
        try {
          const url = new URL(window.location.href);
          if (url.pathname === '/watch') {
            return url.searchParams.get('v');
          }
        } catch (_) {}
        return null;
      }

      function showToast(text) {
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

      function notifyVideoChanged(videoId) {
        try {
          if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.hmTube) {
            window.webkit.messageHandlers.hmTube.postMessage({
              type: 'videoChanged',
              videoId: videoId || ''
            });
          }
        } catch (_) {}
      }

      function notifySponsorSkipped(category) {
        try {
          if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.hmTube) {
            window.webkit.messageHandlers.hmTube.postMessage({
              type: 'sponsorSkipped',
              category: category || 'sponsor'
            });
          }
        } catch (_) {}
      }

      window.__hmTubeSetSponsorSegments = function(videoId, segments) {
        if (videoId !== currentVideoId) return;
        activeSegments = Array.isArray(segments) ? segments : [];
        skippedUUIDs = {};
      };

      function checkVideoRoute() {
        const vid = extractVideoId();
        if (vid !== currentVideoId) {
          currentVideoId = vid;
          activeSegments = [];
          skippedUUIDs = {};
          if (vid) {
            notifyVideoChanged(vid);
          }
        }
      }

      function checkSkipSegments() {
        if (!currentVideoId || !activeSegments.length) return;
        const player = document.querySelector('#movie_player, .html5-video-player');
        if (player && (player.classList.contains('ad-showing') || player.classList.contains('ad-interrupting'))) {
          return;
        }
        const video = document.querySelector('video');
        if (!video || video.paused || !Number.isFinite(video.currentTime)) return;

        const now = video.currentTime;
        for (let i = 0; i < activeSegments.length; i++) {
          const seg = activeSegments[i];
          if (skippedUUIDs[seg.uuid]) continue;
          if (now >= seg.start && now < seg.end - 0.35) {
            skippedUUIDs[seg.uuid] = true;
            video.currentTime = seg.end;
            const label = CATEGORY_LABELS[seg.category] || 'đoạn tài trợ';
            showToast('SponsorBlock: Đã bỏ qua ' + label);
            notifySponsorSkipped(seg.category);
            break;
          }
        }
      }

      window.addEventListener('popstate', checkVideoRoute);
      window.addEventListener('yt-navigate-finish', checkVideoRoute);

      setInterval(checkVideoRoute, 700);
      setInterval(checkSkipSegments, 350);
      checkVideoRoute();
    })();
    """#
}
