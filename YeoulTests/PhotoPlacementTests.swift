import XCTest
import SwiftData

// 고른 사진이 찍은 날짜의 자리로 가는지 (Shared/Support/PhotoPlacement.swift).

@MainActor
final class PhotoPlacementTests: XCTestCase {
    private var container: ModelContainer!
    private var timeline: Timeline!
    private let calendar = Calendar(identifier: .gregorian)

    override func setUp() async throws {
        container = try ModelContainer(
            for: Store.schema,
            configurations: ModelConfiguration(schema: Store.schema, isStoredInMemoryOnly: true,
                                               cloudKitDatabase: .none)
        )
        timeline = Timeline(name: "여행", colorHex: TimelinePalette.hexes[0])
        container.mainContext.insert(timeline)
    }

    private func day(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func photo(_ date: Date, _ byte: UInt8) -> PhotoPlacement.Photo {
        .init(takenAt: date, data: Data([byte]))
    }

    func testPhotosBecomeMomentsOnTheDayTheyWereTaken() {
        let placed = PhotoPlacement.place([photo(day(2024, 8, 3), 2), photo(day(2019, 5, 1), 1)],
                                          in: timeline, calendar: calendar)

        XCTAssertEqual(placed.map(\.date), [day(2019, 5, 1), day(2024, 8, 3)])
        XCTAssertEqual(timeline.sortedEvents.map(\.photoData), [Data([1]), Data([2])])
        XCTAssertTrue(placed.allSatisfy { $0.precision == .day })
    }

    func testPhotoJoinsTheMomentAlreadyWrittenForThatDay() {
        let written = TimelineEvent(date: day(2024, 8, 3, hour: 9), title: "제주 도착")
        timeline.add(written)

        let placed = PhotoPlacement.place([photo(day(2024, 8, 3, hour: 18), 7)], in: timeline, calendar: calendar)

        XCTAssertEqual(timeline.sortedEvents.count, 1)
        XCTAssertEqual(written.photoData, Data([7]))
        XCTAssertEqual(written.title, "제주 도착")
        XCTAssertTrue(placed.first === written)
    }

    /// 그날 순간이 하나뿐이면 첫 사진만 거기 붙고, 나머지는 같은 날의 새 순간이 된다.
    func testSecondPhotoOfTheDayGetsItsOwnMoment() {
        timeline.add(TimelineEvent(date: day(2024, 8, 3), title: "제주 도착"))

        PhotoPlacement.place([photo(day(2024, 8, 3, hour: 10), 1), photo(day(2024, 8, 3, hour: 15), 2)],
                             in: timeline, calendar: calendar)

        XCTAssertEqual(timeline.sortedEvents.count, 2)
        XCTAssertEqual(Set(timeline.sortedEvents.compactMap(\.photoData)), [Data([1]), Data([2])])
    }

    func testMomentsThatHaveAPhotoOrOnlyAYearAreLeftAlone() {
        let withPhoto = TimelineEvent(date: day(2024, 8, 3), title: "이미 사진 있음", photoData: Data([9]))
        let yearOnly = TimelineEvent(date: day(2024, 1, 1), title: "2024년 어느 날", precision: .year)
        timeline.add(withPhoto)
        timeline.add(yearOnly)

        PhotoPlacement.place([photo(day(2024, 8, 3), 1), photo(day(2024, 1, 1), 2)], in: timeline, calendar: calendar)

        XCTAssertEqual(withPhoto.photoData, Data([9]))
        XCTAssertNil(yearOnly.photoData)
        XCTAssertEqual(timeline.sortedEvents.count, 4)
    }

    // MARK: 흘려 보낼 기간

    func testFlowRangeSpansFirstToLastMoment() {
        let range = PhotoPlacement.flowRange(moments: [day(2024, 3, 2), day(2020, 5, 1), day(2022, 1, 1)],
                                             now: day(2026, 1, 1), calendar: calendar)
        XCTAssertEqual(range.lowerBound, day(2020, 5, 1, hour: 0))
        XCTAssertEqual(range.upperBound, day(2024, 3, 3, hour: 0))
    }

    func testFlowRangeWithOneMomentReachesToNow() {
        let now = day(2026, 1, 1)
        let past = PhotoPlacement.flowRange(moments: [day(2024, 3, 2)], now: now, calendar: calendar)
        XCTAssertEqual(past.lowerBound, day(2024, 3, 2, hour: 0))
        XCTAssertEqual(past.upperBound, now)

        let future = PhotoPlacement.flowRange(moments: [day(2026, 6, 1)], now: now, calendar: calendar)
        XCTAssertEqual(future.lowerBound, now)
        XCTAssertEqual(future.upperBound, day(2026, 6, 2, hour: 0))
    }

    func testFlowRangeWithoutMomentsIsThePastYear() {
        let now = day(2026, 1, 1)
        let range = PhotoPlacement.flowRange(moments: [], now: now, calendar: calendar)
        XCTAssertEqual(range.lowerBound, day(2025, 1, 1))
        XCTAssertEqual(range.upperBound, now)
    }
}
