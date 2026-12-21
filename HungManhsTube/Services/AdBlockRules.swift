import Foundation
import WebKit

enum AdBlockRules {
    static let identifier = "com.hungmanhstube.adblock.rules.v4"

    /// Apple WebKit Content Blocker rules (fast anchored regexes, no slow mid-string wildcards).
    /// Note: ad_break / get_midroll_info are answered with instant 200 OK `{}` in JS so YouTube's
    /// player never stalls or retries on network failure before starting video playback.
    static let jsonString: String = #"""
    [
      {
        "trigger": {
          "url-filter": "^https?://([^/]+\\.)?doubleclick\\.net/"
        },
        "action": { "type": "block" }
      },
      {
        "trigger": {
          "url-filter": "^https?://([^/]+\\.)?googlesyndication\\.com/"
        },
        "action": { "type": "block" }
      },
      {
        "trigger": {
          "url-filter": "^https?://([^/]+\\.)?googleadservices\\.com/"
        },
        "action": { "type": "block" }
      },
      {
        "trigger": {
          "url-filter": "^https?://adservice\\.google\\."
        },
        "action": { "type": "block" }
      },
      {
        "trigger": {
          "url-filter": "^https?://ads\\.youtube\\.com/"
        },
        "action": { "type": "block" }
      },
      {
        "trigger": {
          "url-filter": "^https?://([^/]+\\.)?google-analytics\\.com/"
        },
        "action": { "type": "block" }
      },
      {
        "trigger": {
          "url-filter": "^https?://([^/]+\\.)?googletagmanager\\.com/"
        },
        "action": { "type": "block" }
      },
      {
        "trigger": {
          "url-filter": "^https?://([^/]+\\.)?youtube\\.com/pagead/"
        },
        "action": { "type": "block" }
      },
      {
        "trigger": {
          "url-filter": "^https?://([^/]+\\.)?youtube\\.com/api/stats/ads"
        },
        "action": { "type": "block" }
      },
      {
        "trigger": {
          "url-filter": "^https?://([^/]+\\.)?youtube\\.com/api/stats/atr"
        },
        "action": { "type": "block" }
      },
      {
        "trigger": {
          "url-filter": "^https?://([^/]+\\.)?youtube\\.com/pcs/activeview"
        },
        "action": { "type": "block" }
      },
      {
        "trigger": {
          "url-filter": "^https?://([^/]+\\.)?youtube\\.com/ad_data_204"
        },
        "action": { "type": "block" }
      },
      {
        "trigger": {
          "url-filter": "^https?://([^/]+\\.)?google\\.com/pagead/"
        },
        "action": { "type": "block" }
      },
      {
        "trigger": {
          "url-filter": "^https?://([^/]+\\.)?youtube\\.com/.*",
          "resource-type": ["document"]
        },
        "action": {
          "type": "css-display-none",
          "selector": "ytm-promoted-sparkles-web-renderer, ytm-promoted-video-renderer, ytm-in-feed-ad-layout-renderer, ad-slot-renderer, ytm-ad-slot-renderer, ytm-companion-ad-renderer, ytm-statement-banner-renderer, ytm-mealbar-promo-renderer, ytm-upsell-dialog-renderer, ytm-brand-video-singleton-renderer, ytd-ad-slot-renderer, ytd-promoted-sparkles-web-renderer, ytd-promoted-video-renderer, ytd-in-feed-ad-layout-renderer, ytd-banner-promo-renderer, ytd-statement-banner-renderer, ytd-action-companion-ad-renderer, ytd-display-ad-renderer, ytd-masthead-ad-v3-renderer, ytd-player-legacy-desktop-watch-ads-renderer, ytd-mealbar-promo-renderer, #player-ads, #masthead-ad, .ytp-ad-overlay-container, .ytp-ad-message-container, .ytp-ad-action-interstitial, .ytp-ad-player-overlay, .ytp-ad-player-overlay-layout, .ytp-ad-preview-container, .ytp-ad-skip-button-container, .ytp-ad-skip-button-slot"
        }
      }
    ]
    """#

    /// Fast startup path: looks up the precompiled rule list from disk first (<1ms)
    /// and only compiles when not cached yet.
    @MainActor
    static func loadOrCompile() async -> WKContentRuleList? {
        if let cached = await lookUpCached() {
            return cached
        }
        return await compile()
    }

    @MainActor
    private static func lookUpCached() async -> WKContentRuleList? {
        await withCheckedContinuation { continuation in
            WKContentRuleListStore.default().lookUpContentRuleList(forIdentifier: identifier) { ruleList, _ in
                continuation.resume(returning: ruleList)
            }
        }
    }

    @MainActor
    static func compile() async -> WKContentRuleList? {
        await withCheckedContinuation { continuation in
            WKContentRuleListStore.default().compileContentRuleList(
                forIdentifier: identifier,
                encodedContentRuleList: jsonString
            ) { ruleList, error in
                if let error {
                    print("[HungManhsTube] Lỗi biên dịch bộ quy tắc chặn quảng cáo: \(error.localizedDescription)")
                }
                continuation.resume(returning: ruleList)
            }
        }
    }
}
