import Foundation
import Testing
@testable import SideBarAI

@MainActor
struct UsageHistoryTests {
    @Test
    func keepsSpacedSamplesPersistsAndPrunesOldOnes() throws {
        let suiteName = "SideBarAITests.UsageHistory.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        var history = UsageHistory(defaults: defaults)

        // Refreshes a minute apart collapse to the first sample plus the newest one.
        for (minute, used) in [(0.0, 10.0), (1, 20), (2, 30)] {
            history.record([record(used: used)], now: start.addingTimeInterval(minute * 60))
        }
        #expect(history.samples["claude"]?.map(\.percent) == [10, 30])

        history.record([record(used: 40)], now: start.addingTimeInterval(UsageHistory.spacing * 2))
        history.record([record(used: 50)], now: start.addingTimeInterval(UsageHistory.spacing * 2 + 60))
        #expect(UsageHistory(defaults: defaults).samples["claude"]?.map(\.percent) == [10, 40, 50])

        // A record without usage adds nothing, and samples past retention are dropped.
        history.record(
            [ProviderRecord(provider: .claude, state: .unavailable(message: "fixture"))],
            now: start.addingTimeInterval(UsageHistory.retention + UsageHistory.spacing * 3)
        )
        #expect(history.samples.isEmpty)
    }

    private func record(used: Double) -> ProviderRecord {
        ProviderRecord(
            provider: .claude,
            state: .usage(
                UsageSnapshot(
                    windows: [
                        UsageWindow(
                            id: "primary",
                            label: "Primary",
                            used: used,
                            limit: 100,
                            unit: .percent,
                            resetDate: nil,
                            providerReportedPercentage: true
                        )
                    ],
                    updatedAt: Date(),
                    accountLabel: nil,
                    planLabel: nil,
                    sourceLabel: "fixture"
                )
            )
        )
    }
}
