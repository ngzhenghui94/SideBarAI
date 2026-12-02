import Foundation

/// Each card's peak quota percentage over the last week, kept so the card can draw a trend line.
struct UsageHistory {
    struct Sample: Codable, Equatable {
        let date: Date
        let percent: Int
    }

    static let retention: TimeInterval = 7 * 24 * 60 * 60
    static let spacing: TimeInterval = 30 * 60
    private static let defaultsKey = "SideBarAI.usageHistory"

    private let defaults: UserDefaults
    private(set) var samples: [String: [Sample]]

    init(defaults: UserDefaults) {
        self.defaults = defaults
        samples = defaults.data(forKey: Self.defaultsKey)
            .flatMap { try? JSONDecoder().decode([String: [Sample]].self, from: $0) } ?? [:]
    }

    mutating func record(_ records: [ProviderRecord], now: Date = Date()) {
        for record in records {
            guard let percent = QuotaSummary.highestPercentage(in: [record]) else { continue }
            var series = samples[record.recordID] ?? []
            // The newest sample is provisional until it is `spacing` past the one before it,
            // so a 1-minute refresh schedule cannot grow the stored series.
            if series.count >= 2,
               series[series.count - 1].date.timeIntervalSince(series[series.count - 2].date) < Self.spacing {
                series.removeLast()
            }
            series.append(Sample(date: now, percent: percent))
            samples[record.recordID] = series
        }

        // Dropping future-dated samples keeps each series ordered after a clock change.
        let cutoff = now.addingTimeInterval(-Self.retention)
        samples = samples.compactMapValues { series in
            let kept = series.filter { $0.date >= cutoff && $0.date <= now }
            return kept.isEmpty ? nil : kept
        }
        if let data = try? JSONEncoder().encode(samples) {
            defaults.set(data, forKey: Self.defaultsKey)
        }
    }
}
