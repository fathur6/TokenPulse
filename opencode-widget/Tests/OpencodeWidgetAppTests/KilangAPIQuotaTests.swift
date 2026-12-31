import Foundation
import XCTest
@testable import OpencodeWidgetApp
import OpencodeWidgetShared

@MainActor
final class KilangAPIQuotaTests: XCTestCase {
    func testQuotaDecodesUncappedKeysAndUsesEffectiveCredits() throws {
        let quota = try XCTUnwrap(KilangAPIQuota.decode(Self.quotaJSON))
        XCTAssertNil(quota.creditCap)
        XCTAssertEqual(quota.creditsUsed, 12_345)
        XCTAssertEqual(quota.effectiveCredits, 40_000)
        XCTAssertEqual(KilangAPIQuota.ringgit(quota.effectiveCredits), 4)
        XCTAssertEqual(quota.expiries.map(\.label), ["Paid credit"])
        XCTAssertNil(KilangAPIQuota.decode(Data(#"{"error":{"code":"auth_error"}}"#.utf8)))
    }

    func testHistorySurvivesFailedPollAndIsIsolatedByKey() async throws {
        let suite = "KilangAPIQuotaTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = Store()
        let quota = try XCTUnwrap(KilangAPIQuota.decode(Self.quotaJSON))
        let monitor = KilangAPIMonitor(defaults: defaults, store: store, fetch: { key in
            key == "first" ? quota : nil
        })
        let initial = await monitor.refresh()
        XCTAssertEqual(initial.history.count, 1)
        let repeated = await monitor.refresh()
        XCTAssertEqual(repeated.history.count, 1)

        let offline = KilangAPIMonitor(defaults: defaults, store: store, fetch: { _ in nil })
        let cached = await offline.refresh()
        XCTAssertEqual(cached.history.last?.creditsUsed, quota.creditsUsed)
        XCTAssertNil(cached.quota)

        _ = await store.upsert("second", for: .kilangAPI)
        let replaced = await offline.refresh()
        XCTAssertTrue(replaced.history.isEmpty)
    }

    private static let quotaJSON = Data("""
        {"active":true,"wallet_credits":50000,"credit_cap":null,
         "credits_used":12345,"credits_remaining":null,"effective_credits":40000,
         "paid_expires_at":"2027-01-30T00:00:00.000Z","bonus_expires_at":null}
        """.utf8)

    private actor Store: ProviderCredentialStore {
        var value: String? = "first"

        func upsert(_ credential: String, for provider: ProviderID) -> ProviderCredentialStoreError? {
            value = credential
            return nil
        }

        func read(for provider: ProviderID) -> ProviderCredentialReadResult {
            value.map(ProviderCredentialReadResult.value) ?? .notFound
        }

        func remove(for provider: ProviderID) -> ProviderCredentialStoreError? {
            value = nil
            return nil
        }
    }
}
