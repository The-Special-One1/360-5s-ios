import XCTest
@testable import ThreeSixtyFiveS

final class ThreeSixtyFiveSTests: XCTestCase {
    func testRecordingRulesMinDuration() {
        XCTAssertFalse(RecordingRules.isComplete(durationMs: 4_899))
        XCTAssertTrue(RecordingRules.isComplete(durationMs: 4_900))
        XCTAssertTrue(RecordingRules.isComplete(durationMs: 5_000))
    }

    func testCalendarRulesDayIndexAndStatus() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let start = cal.date(from: DateComponents(year: 2026, month: 1, day: 1))!
        let day5 = cal.date(from: DateComponents(year: 2026, month: 1, day: 5))!

        XCTAssertEqual(CalendarRules.dayIndex(for: start, startDate: start, calendar: cal), 1)
        XCTAssertEqual(CalendarRules.dayIndex(for: day5, startDate: start, calendar: cal), 5)
        XCTAssertEqual(CalendarRules.displayStatus(dayDate: start, referenceToday: day5, stored: .empty, calendar: cal), .missed)
        XCTAssertEqual(CalendarRules.displayStatus(dayDate: day5, referenceToday: day5, stored: .empty, calendar: cal), .today)
        XCTAssertEqual(CalendarRules.displayStatus(dayDate: start, referenceToday: day5, stored: .recovered, calendar: cal), .recovered)
    }

    func testPresetsLookupAndFallback() {
        XCTAssertEqual(Presets.byId("cinema_anamorphic").shortName, "Anamorphic")
        XCTAssertEqual(Presets.byId("inexistente").id, Presets.neutral.id)
    }

    func testOriginAwareMenuRespectsMaxFiveActions() {
        let actions = OriginAwareMenu.build(
            for: .init(
                presetId: Presets.cinemaAnamorphic.id,
                desqueeze: 1.33,
                showGrid: true,
                torchOn: false,
                hasTorch: true,
                audioEnabled: true
            )
        )
        XCTAssertLessThanOrEqual(actions.count, 5)
        XCTAssertTrue(actions.contains { $0.id == "desqueeze" })
    }

    func testTimelineRulesNormalization() {
        let tracks = [
            TimelineRules.Track(firstPtsUs: 1000, lastPtsUs: 5_001_000, sampleDurationUs: 33_333),
            TimelineRules.Track(firstPtsUs: 2000, lastPtsUs: 5_002_000, sampleDurationUs: 33_333)
        ]
        XCTAssertEqual(TimelineRules.baseUs(for: tracks), 1000)
        XCTAssertEqual(TimelineRules.lengthUs(for: tracks), 5_034_333)
    }
}
