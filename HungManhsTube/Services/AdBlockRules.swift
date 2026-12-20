import Foundation
import WebKit

enum AdBlockRules {
    static let identifier = "com.hungmanhstube.adblock.rules.v2"

    /// Apple WebKit Content Blocker rules (Safari Content Blocker regex subset).
    /// Blocks YouTube ad networks, ad telemetry, and ad-break endpoints at the network layer.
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
          "url-filter": "^https?://([^/]+\\.)?youtube\\.com/ptracking"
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
          "url-filter": "^https?://([^/]+\\.)?youtube\\.com/get_midroll_info"
        },
        "action": { "type": "block" }
      },
      {
        "trigger": {
          "url-filter": "^https?://([^/]+\\.)?youtube\\.com/youtubei/v1/player/ad_break"
        },
        "action": { "type": "block" }
      },
      {
        "trigger": {
          "url-filter": "^https?://([^/]+\\.)?youtube\\.com/pcs/"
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
          "url-filter": "^https?://([^/]+\\.)?youtube\\.com/error_204\\?.*ad"
        },
        "action": { "type": "block" }
      },
      {
        "trigger": {
          "url-filter": "^https?://([^/]+\\.)?youtube\\.com/generate_204\\?.*ad"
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
          "selector": "ytm-promoted-sparkles-web-renderer, ytm-promoted-video-renderer, ytm-in-feed-ad-layout-renderer, ad-slot-renderer, ytm-ad-slot-renderer, ytm-companion-ad-renderer, ytm-statement-banner-renderer, ytm-mealbar-promo-renderer, ytm-upsell-dialog-renderer, ytm-brand-video-singleton-renderer, ytd-ad-slot-renderer, #masthead-ad, .ytp-ad-overlay-container, .ytp-ad-message-container, .ytp-ad-action-interstitial, .ytp-ad-player-overlay, .ytp-ad-player-overlay-layout, .ytp-ad-preview-container, .ytp-ad-skip-button-container, .ytp-ad-skip-button-slot"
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
