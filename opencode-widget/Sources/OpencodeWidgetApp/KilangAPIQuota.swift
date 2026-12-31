import CryptoKit
import Foundation
#if canImport(OpencodeWidgetShared)
import OpencodeWidgetShared
#endif

struct KilangAPIQuota: Decodable, Sendable {
    let active: Bool
    let creditsUsed: Int64
    let effectiveCredits: Int64
    let creditCap: Int64?
    let paidExpiresAt: String?
    let bonusExpiresAt: String?

    struct Expiry: Identifiable {
        let label: String
        let date: Date
        var id: String { label }
    }

    var expiries: [Expiry] {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let fallback = ISO8601DateFormatter()
        return [("Paid credit", paidExpiresAt), ("Bonus credit", bonusExpiresAt)].compactMap { label, value in
            guard let value, let date = formatter.date(from: value) ?? fallback.date(from: value) else { return nil }
            return Expiry(label: label, date: date)
        }
    }

    static func fetch(key: String, session: URLSession = .shared) async -> Self? {
        var request = URLRequest(url: URL(string: "https://api.kilangapi.com/v1/quota")!,
                                 cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        guard let (data, response) = try? await session.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return decode(data)
    }

    static func decode(_ data: Data) -> Self? {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        guard let quota = try? decoder.decode(Self.self, from: data), quota.active,
              quota.creditsUsed >= 0, quota.effectiveCredits >= 0 else { return nil }
        return quota
    }

    static func ringgit(_ credits: Int64) -> Double {
        Double(credits) / 10_000
    }
}

struct KilangAPISample: Codable, Sendable {
    let observedAt: Date
    let creditsUsed: Int64
    let effectiveCredits: Int64

    var hour: Date {
        Date(timeIntervalSince1970: floor(observedAt.timeIntervalSince1970 / 3_600) * 3_600)
    }
}

@MainActor
final class KilangAPIMonitor {
    struct Reading {
        var quota: KilangAPIQuota?
        var history: [KilangAPISample] = []
        var status = "Configure an API key in Settings"
    }

    private struct Cache: Codable {
        let credentialDigest: Data
        var history: [KilangAPISample]
    }

    private let defaults: UserDefaults
    private let store: any ProviderCredentialStore
    private let fetch: @Sendable (String) async -> KilangAPIQuota?
    private let cacheKey = "kilangapi-hourly-quota-history"

    init(defaults: UserDefaults = .standard,
         store: any ProviderCredentialStore = KeychainProviderCredentialStore(),
         fetch: @escaping @Sendable (String) async -> KilangAPIQuota? = { await KilangAPIQuota.fetch(key: $0) }) {
        self.defaults = defaults
        self.store = store
        self.fetch = fetch
    }

    func refresh() async -> Reading {
        let result = await store.read(for: .kilangAPI)
        guard case let .value(key) = result else {
            if case .notFound = result { defaults.removeObject(forKey: cacheKey) }
            if case .failure = result { return Reading(status: "Keychain unavailable") }
            return Reading()
        }

        let digest = Data(SHA256.hash(data: Data(key.utf8)))
        let previous = defaults.data(forKey: cacheKey).flatMap { try? JSONDecoder().decode(Cache.self, from: $0) }
        var history = previous?.credentialDigest == digest ? previous?.history ?? [] : []
        let quota = await fetch(key)
        let now = Date()
        let cutoff = now.addingTimeInterval(-Double(DeepSeekBalanceHistory.maximumHours) * 3_600)
        history.removeAll { $0.observedAt <= cutoff || $0.observedAt > now }

        if let quota {
            let sample = KilangAPISample(observedAt: now, creditsUsed: quota.creditsUsed, effectiveCredits: quota.effectiveCredits)
            history.removeAll { $0.hour == sample.hour }
            history.append(sample)
        }
        let cache = Cache(credentialDigest: digest, history: history)
        if let data = try? JSONEncoder().encode(cache) { defaults.set(data, forKey: cacheKey) }
        return Reading(quota: quota, history: history, status: quota == nil ? "Refresh failed" : "")
    }
}
