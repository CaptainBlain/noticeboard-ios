import Foundation
import Testing
@testable import NoticeboardKit

@Suite("Date normalisation")
struct DateNormaliserTests {
    let normaliser = DateNormaliser(calendar: TestSupport.calendar, referenceDate: TestSupport.referenceDate)

    @Test func fullDateAndTimesInUserTimeZone() {
        let result = normaliser.normalise(startDate: "2027-06-14", startTime: "19:00", endDate: nil, endTime: "22:30")
        #expect(result.start == TestSupport.date(2027, 6, 14, 19, 0))
        #expect(result.end == TestSupport.date(2027, 6, 14, 22, 30))
        #expect(result.isAllDay == false)
        #expect(result.yearWasInferred == false)
    }

    @Test func yearlessDateLaterThisYearKeepsThisYear() {
        let result = normaliser.normalise(startDate: "--12-20", startTime: "18:00", endDate: nil, endTime: nil)
        #expect(result.start == TestSupport.date(2026, 12, 20, 18, 0))
        #expect(result.yearWasInferred)
    }

    @Test func yearlessDateAlreadyPassedMovesToNextYear() {
        let result = normaliser.normalise(startDate: "--03-14", startTime: nil, endDate: nil, endTime: nil)
        #expect(result.start == TestSupport.date(2027, 3, 14))
        #expect(result.isAllDay)
        #expect(result.yearWasInferred)
    }

    @Test func yearlessDateTodayStaysToday() {
        let result = normaliser.normalise(startDate: "--12-02", startTime: "20:00", endDate: nil, endTime: nil)
        #expect(result.start == TestSupport.date(2026, 12, 2, 20, 0))
    }

    @Test func plainMonthDayIsAlsoAccepted() {
        let result = normaliser.normalise(startDate: "01-09", startTime: nil, endDate: nil, endTime: nil)
        #expect(result.start == TestSupport.date(2027, 1, 9))
    }

    @Test func leapDayFindsNextLeapYear() {
        let result = normaliser.normalise(startDate: "--02-29", startTime: nil, endDate: nil, endTime: nil)
        #expect(result.start == TestSupport.date(2028, 2, 29))
    }

    @Test func yearlessEndDateFollowsStart() {
        let result = normaliser.normalise(startDate: "--12-30", startTime: nil, endDate: "--01-02", endTime: nil)
        #expect(result.start == TestSupport.date(2026, 12, 30))
        #expect(result.end == TestSupport.date(2027, 1, 2))
        #expect(result.isAllDay)
    }

    @Test func endTimeBeforeStartRunsPastMidnight() {
        let result = normaliser.normalise(startDate: "2027-01-16", startTime: "22:00", endDate: nil, endTime: "02:00")
        #expect(result.end == TestSupport.date(2027, 1, 17, 2, 0))
    }

    @Test func multiDayEventWithoutEndTimeEndsThatEvening() {
        let result = normaliser.normalise(startDate: "2027-07-01", startTime: "10:00", endDate: "2027-07-03", endTime: nil)
        #expect(result.end == TestSupport.date(2027, 7, 3, 23, 59))
    }

    @Test(arguments: ["2027-02-30", "tomorrow", "", "2027/01/01", "--13-01"])
    func unreadableDatesGiveNoStart(input: String) {
        let result = normaliser.normalise(startDate: input, startTime: "19:00", endDate: nil, endTime: nil)
        #expect(result.start == nil)
        #expect(result.end == nil)
    }

    @Test func invalidTimeFallsBackToAllDay() {
        let result = normaliser.normalise(startDate: "2027-01-16", startTime: "25:61", endDate: nil, endTime: nil)
        #expect(result.start == TestSupport.date(2027, 1, 16))
        #expect(result.isAllDay)
    }

    @Test func timeOnlyWithoutDateGivesNothing() {
        let result = normaliser.normalise(startDate: nil, startTime: "19:00", endDate: nil, endTime: nil)
        #expect(result.start == nil)
    }
}
