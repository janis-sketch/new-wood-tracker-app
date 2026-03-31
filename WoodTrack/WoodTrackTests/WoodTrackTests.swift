import XCTest
import SwiftData
@testable import WoodTrack

final class WoodTrackTests: XCTestCase {

    // MARK: - BurnRateCalculator

    func testBurnRateWithTwoSnapshots() throws {
        let pileID = UUID()
        let snapshots = [
            makeSnapshot(logCount: 120, daysAgo: 0),
            makeSnapshot(logCount: 148, daysAgo: 7),
        ]
        let rate = BurnRateCalculator.burnRate(snapshots: snapshots)
        XCTAssertNotNil(rate)
        // 28 logs over 7 days = 4 logs/day
        XCTAssertEqual(rate!, 4.0, accuracy: 0.01)
        _ = pileID  // suppress warning
    }

    func testBurnRateRequiresAtLeastTwoSnapshots() {
        let snapshots = [makeSnapshot(logCount: 100, daysAgo: 0)]
        let rate = BurnRateCalculator.burnRate(snapshots: snapshots)
        XCTAssertNil(rate)
    }

    func testDaysRemaining() {
        let days = BurnRateCalculator.daysRemaining(currentCount: 100, burnRate: 5.0)
        XCTAssertEqual(days, 20)
    }

    func testDaysRemainingZeroBurnRate() {
        let days = BurnRateCalculator.daysRemaining(currentCount: 100, burnRate: 0)
        XCTAssertNil(days)
    }

    func testProjectedEmptyDateIsInFuture() {
        let date = BurnRateCalculator.projectedEmptyDate(currentCount: 100, burnRate: 10.0)
        XCTAssertNotNil(date)
        XCTAssertGreaterThan(date!, Date())
    }

    func testSeasonCost() {
        let seasonStart = Calendar.current.date(byAdding: .month, value: -3, to: .now)!
        let deliveries = [
            makeDelivery(price: 150, date: .now),
            makeDelivery(price: 200, date: Calendar.current.date(byAdding: .month, value: -1, to: .now)!),
            makeDelivery(price: 99,  date: Calendar.current.date(byAdding: .month, value: -5, to: .now)!),
        ]
        let cost = BurnRateCalculator.seasonCost(deliveries: deliveries, seasonStart: seasonStart)
        XCTAssertEqual(cost, 350, accuracy: 0.01)  // 150 + 200; the 99 is before season start
    }

    func testKWhEquivalent() {
        let wt = WoodType(name: "Oak", heatValueKWhPerKg: 4.2, avgKgPerLog: 3.0, icon: "🌳")
        let kwh = BurnRateCalculator.kWhEquivalent(logsCount: 10, woodType: wt)
        XCTAssertEqual(kwh, 126.0, accuracy: 0.01) // 10 * 3.0 * 4.2
    }

    func testCO2SavedVsGas() {
        let wt = WoodType(name: "Oak", heatValueKWhPerKg: 4.2, avgKgPerLog: 3.0, icon: "🌳")
        let co2 = BurnRateCalculator.co2SavedVsGas(logsCount: 10, woodType: wt)
        // 126 kWh * 0.204 kg CO2/kWh
        XCTAssertEqual(co2, 126.0 * 0.204, accuracy: 0.01)
    }

    // MARK: - WoodType defaults

    func testDefaultWoodTypesCount() {
        XCTAssertEqual(WoodType.defaults.count, 8)
    }

    func testDefaultWoodTypesHaveValidHeatValues() {
        for wt in WoodType.defaults {
            XCTAssertGreaterThan(wt.heatValueKWhPerKg, 0, "Heat value for \(wt.name) must be > 0")
            XCTAssertGreaterThan(wt.avgKgPerLog, 0, "Avg kg/log for \(wt.name) must be > 0")
            XCTAssertFalse(wt.name.isEmpty)
        }
    }

    // MARK: - Monthly burn totals

    func testMonthlyBurnTotals() {
        let cal = Calendar.current
        let monthAgo = cal.date(byAdding: .month, value: -1, to: .now)!
        let snapshots = [
            makeSnapshot(logCount: 50,  takenAt: .now),
            makeSnapshot(logCount: 100, takenAt: monthAgo),
        ]
        let totals = BurnRateCalculator.monthlyBurnTotals(snapshots: snapshots)
        // 50 logs burned in the current month (100 → 50)
        XCTAssertFalse(totals.isEmpty)
        XCTAssertEqual(totals.last?.logsConsumed, 50)
    }

    // MARK: - Helpers

    private func makeSnapshot(logCount: Int, daysAgo: Double = 0) -> Snapshot {
        let takenAt = Date(timeIntervalSinceNow: -daysAgo * 86_400)
        return makeSnapshot(logCount: logCount, takenAt: takenAt)
    }

    private func makeSnapshot(logCount: Int, takenAt: Date) -> Snapshot {
        Snapshot(takenAt: takenAt, photoPath: "/tmp/test.jpg", logCount: logCount)
    }

    private func makeDelivery(price: Double, date: Date = .now) -> Delivery {
        Delivery(date: date, logCount: 100, priceTotal: price)
    }
}
