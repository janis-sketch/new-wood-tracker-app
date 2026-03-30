import Foundation

enum BurnRateCalculator {

    // Average logs/day over the last 7 days using the two most recent snapshots.
    // Falls back to the full interval between the two most recent snapshots.
    static func burnRate(snapshots: [Snapshot]) -> Double? {
        let sorted = snapshots.sorted { $0.takenAt > $1.takenAt }
        guard sorted.count >= 2 else { return nil }
        let newest = sorted[0]
        let previous = sorted[1]
        let delta = newest.logCount < previous.logCount
            ? Double(previous.logCount - newest.logCount)
            : Double(newest.logCount - previous.logCount)
        let days = previous.takenAt.distance(to: newest.takenAt) / 86_400
        guard days > 0 else { return nil }
        // If interval is > 7 days, clamp to a 7-day window proportionally
        let clampedDays = min(days, 7.0)
        let ratio = clampedDays / days
        return max(0, (delta * ratio) / clampedDays)
    }

    // Days until pile is empty at given burn rate
    static func daysRemaining(currentCount: Int, burnRate: Double) -> Int? {
        guard burnRate > 0 else { return nil }
        return max(0, Int(ceil(Double(currentCount) / burnRate)))
    }

    // Calendar date when pile runs out
    static func projectedEmptyDate(currentCount: Int, burnRate: Double) -> Date? {
        guard let days = daysRemaining(currentCount: currentCount, burnRate: burnRate) else { return nil }
        return Calendar.current.date(byAdding: .day, value: days, to: .now)
    }

    // Sum of delivery costs since the season started
    static func seasonCost(deliveries: [Delivery], seasonStart: Date) -> Double {
        deliveries
            .filter { $0.date >= seasonStart }
            .reduce(0) { $0 + $1.priceTotal }
    }

    // Average cost per log across all deliveries
    static func avgCostPerLog(deliveries: [Delivery]) -> Double? {
        let total = deliveries.reduce(0) { $0 + $1.priceTotal }
        let logs = deliveries.reduce(0) { $0 + $1.logCount }
        guard logs > 0 else { return nil }
        return total / Double(logs)
    }

    // kWh equivalent for a number of logs
    static func kWhEquivalent(logsCount: Int, woodType: WoodType?) -> Double {
        let kgPerLog = woodType?.avgKgPerLog ?? 2.5
        let kwhPerKg = woodType?.heatValueKWhPerKg ?? 4.0
        return Double(logsCount) * kgPerLog * kwhPerKg
    }

    // CO2 saved versus gas heating for the same energy (kg CO2)
    // Gas emits ~0.204 kg CO2/kWh (IPCC avg); wood is lifecycle-neutral
    static func co2SavedVsGas(logsCount: Int, woodType: WoodType?) -> Double {
        let kwh = kWhEquivalent(logsCount: logsCount, woodType: woodType)
        return kwh * 0.204
    }

    // Trees equivalent (avg firewood log volume ≈ 0.008 m³, avg tree stem ≈ 0.5 m³)
    static func treesEquivalent(logsCount: Int) -> Double {
        let logVolume = 0.008  // m³
        let treeVolume = 0.5   // m³
        return Double(logsCount) * logVolume / treeVolume
    }

    // 7-day rolling daily burn (array of (date, logsPerDay) for charting)
    static func dailyBurnSeries(snapshots: [Snapshot], days: Int = 30) -> [(date: Date, logsPerDay: Double)] {
        let sorted = snapshots.sorted { $0.takenAt < $1.takenAt }
        guard sorted.count >= 2 else { return [] }
        var result: [(date: Date, logsPerDay: Double)] = []
        for i in 1..<sorted.count {
            let prev = sorted[i - 1]
            let curr = sorted[i]
            let burned = Double(max(0, prev.logCount - curr.logCount))
            let interval = prev.takenAt.distance(to: curr.takenAt) / 86_400
            guard interval > 0 else { continue }
            result.append((date: curr.takenAt, logsPerDay: burned / interval))
        }
        return result
    }

    // Monthly totals for the current season (for bar chart)
    static func monthlyBurnTotals(snapshots: [Snapshot]) -> [(month: Date, logsConsumed: Int)] {
        let sorted = snapshots.sorted { $0.takenAt < $1.takenAt }
        guard sorted.count >= 2 else { return [] }

        var monthlyMap: [DateComponents: Int] = [:]
        let cal = Calendar.current
        for i in 1..<sorted.count {
            let burned = max(0, sorted[i - 1].logCount - sorted[i].logCount)
            let components = cal.dateComponents([.year, .month], from: sorted[i].takenAt)
            monthlyMap[components, default: 0] += burned
        }
        return monthlyMap.compactMap { key, val in
            guard let date = cal.date(from: key) else { return nil }
            return (month: date, logsConsumed: val)
        }.sorted { $0.month < $1.month }
    }
}
