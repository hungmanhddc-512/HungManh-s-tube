import CryptoKit
import Foundation

struct SponsorSegment: Codable, Equatable {
    let start: Double
    let end: Double
    let category: String
    let uuid: String
}

/// Fetches skip segments from the public SponsorBlock API using the privacy-preserving
/// SHA-256 hash-prefix endpoint (runs natively via URLSession to bypass YouTube CSP).
actor SponsorBlockService {
    static let shared = SponsorBlockService()

    private struct HashEntryResponse: Decodable {
        let videoID: String
        let segments: [RawSegment]
    }

    private struct RawSegment: Decodable {
        let segment: [Double]
        let category: String
        let actionType: String?
        let UUID: String
    }

    private var cache: [String: [SponsorSegment]] = [:]

    func fetchSegments(for videoID: String, categories: [String]) async -> [SponsorSegment] {
        guard !videoID.isEmpty, !categories.isEmpty else { return [] }

        let cacheKey = "\(videoID)|\(categories.sorted().joined(separator: ","))"
        if let cached = cache[cacheKey] {
            return cached
        }

        let hashPrefix = sha256Prefix(of: videoID, length: 4)
        guard
            let categoriesJSONData = try? JSONEncoder().encode(categories),
            let categoriesJSON = String(data: categoriesJSONData, encoding: .utf8)
        else {
            return []
        }

        var components = URLComponents(string: "https://sponsor.ajay.app/api/skipSegments/\(hashPrefix)")
        components?.queryItems = [
            URLQueryItem(name: "categories", value: categoriesJSON),
            URLQueryItem(name: "actionTypes", value: #"["skip"]"#)
        ]

        guard let url = components?.url else { return [] }

        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        request.setValue("HungManhsTube/1.1 (iOS)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else { return [] }
            if httpResponse.statusCode == 404 {
                cache[cacheKey] = []
                return []
            }
            guard (200..<300).contains(httpResponse.statusCode) else { return [] }

            let decoded = try JSONDecoder().decode([HashEntryResponse].self, from: data)
            let matched = decoded.first { $0.videoID == videoID }
            let segments: [SponsorSegment] = (matched?.segments ?? []).compactMap { raw in
                guard raw.segment.count == 2 else { return nil }
                let start = raw.segment[0]
                let end = raw.segment[1]
                guard end > start else { return nil }
                return SponsorSegment(start: start, end: end, category: raw.category, uuid: raw.UUID)
            }
            .sorted { $0.start < $1.start }

            // Cap cache size to keep memory footprint tiny
            if cache.count > 100 {
                cache.removeAll()
            }
            cache[cacheKey] = segments
            return segments
        } catch {
            return []
        }
    }

    func clearCache() {
        cache.removeAll()
    }

    private func sha256Prefix(of input: String, length: Int) -> String {
        let digest = SHA256.hash(data: Data(input.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return String(hex.prefix(length))
    }
}
