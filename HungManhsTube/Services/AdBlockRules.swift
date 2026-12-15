import Foundation
import WebKit

enum AdBlockRules {
    static let identifier = "com.hungmanhstube.adblock.rules.v1"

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
          "url-filter": "^https?://([^/]+\\.)?youtube\\.com/pcs/activeview"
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
          "selector": "ytm-promoted-sparkles-web-renderer, ytm-promoted-video-renderer, ytm-in-feed-ad-layout-renderer, ad-slot-renderer, ytm-ad-slot-renderer, ytm-companion-ad-renderer, ytm-statement-banner-renderer, ytd-ad-slot-renderer, #masthead-ad, .ytp-ad-overlay-container"
        }
      }
    ]
    """#

    @MainActor
    static func compile() async -> WKContentRuleList? {
        await withCheckedContinuation { continuation in
            WKContentRuleListStore.default().compileContentRuleList(
                forIdentifier: identifier,
                encodedContentRuleList: jsonString
            ) { ruleList, error in
                if let error {
                    print("[HungManhsTube] Failed to compile content rule list: \(error.localizedDescription)")
                }
                continuation.resume(returning: ruleList)
            }
        }
    }
}
