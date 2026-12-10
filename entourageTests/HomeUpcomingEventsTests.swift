import XCTest
@testable import entourage

/// Section « Événements à venir » de la home (EN-9939) : fusion inscrits + proches, filtres, ordre, plafond de 5,
/// ce que la section affiche quand un appel échoue, et format court de la date.
final class HomeUpcomingEventsTests: XCTestCase {

    /// « Maintenant » fixe : 10 déc. 2026, 12 h UTC.
    private let now = Date(timeIntervalSince1970: 1_796_904_000)

    private func event(_ id: Int, start: String, end: String? = nil, status: String = "open", member: Bool = false) throws -> Event {
        let ends = end.map { #", "ends_at": "\#($0)""# } ?? ""
        let json = #"{"id": \#(id), "uuid": "u\#(id)", "uuid_v2": "v\#(id)", "status": "\#(status)", "title": "Événement \#(id)", "online": false, "member": \#(member), "metadata": {"starts_at": "\#(start)"\#(ends)}}"#
        var event = try JSONDecoder().decode(Event.self, from: Data(json.utf8))
        event.isMember = member
        return event
    }

    private func day(_ d: Int, hour: Int = 10) -> String { String(format: "2026-12-%02dT%02d:00:00.000+00:00", d, hour) }

    private func ids(_ items: [HomeUpcomingEventItem]) -> [Int] { items.map { $0.event.uid } }

    func testRegisteredComeFirstThenNearbyEachByDate() throws {
        let registered = [try event(1, start: day(20)), try event(2, start: day(14))]
        let nearby = [try event(3, start: day(12)), try event(4, start: day(18)), try event(5, start: day(11))]
        let items = HomeUpcomingEvents.merge(registered: registered, nearby: nearby, now: now)
        XCTAssertEqual(ids(items), [2, 1, 5, 3, 4])
        XCTAssertEqual(items.map { $0.isRegistered }, [true, true, false, false, false])
    }

    func testAnEventInBothListsAppearsOnceAsRegistered() throws {
        let both = try event(7, start: day(15))
        let items = HomeUpcomingEvents.merge(registered: [both], nearby: [try event(8, start: day(11)), both], now: now)
        XCTAssertEqual(ids(items), [7, 8])
        XCTAssertTrue(items[0].isRegistered)
        XCTAssertFalse(items[1].isRegistered)
    }

    func testANearbyEventTheMemberJoinedGetsTheBadgeAndComesWithTheRegisteredOnes() throws {
        let items = HomeUpcomingEvents.merge(registered: [try event(1, start: day(20))],
                                             nearby: [try event(2, start: day(11)), try event(3, start: day(12), member: true)], now: now)
        XCTAssertEqual(ids(items), [3, 1, 2])
        XCTAssertEqual(items.map { $0.isRegistered }, [true, true, false])
    }

    func testCancelledAndFinishedEventsAreDropped() throws {
        let registered = [try event(1, start: day(5), end: day(5, hour: 11)),                 // terminé
                          try event(2, start: day(15), status: "cancelled"),                   // annulé
                          try event(3, start: day(15), status: "closed"),                      // clôturé
                          try event(4, start: day(10, hour: 9), end: day(10, hour: 18)),       // en cours
                          try event(5, start: day(16))]
        let nearby = [try event(6, start: day(9)), try event(7, start: day(17), status: "cancelled")]
        XCTAssertEqual(ids(HomeUpcomingEvents.merge(registered: registered, nearby: nearby, now: now)), [4, 5])
    }

    func testAtMostFiveEventsRegisteredFirst() throws {
        let registered = [try event(1, start: day(25)), try event(2, start: day(26))]
        let nearby = (11...17).map { try! event($0, start: day($0)) }
        let items = HomeUpcomingEvents.merge(registered: registered, nearby: nearby, now: now)
        XCTAssertEqual(ids(items), [1, 2, 11, 12, 13])
    }

    func testFewerThanFiveEventsShowsWhatExists() throws {
        XCTAssertEqual(ids(HomeUpcomingEvents.merge(registered: [], nearby: [try event(1, start: day(15))], now: now)), [1])
    }

    // MARK: - Ce que la section montre selon les appels

    func testNothingToShowUntilAnAnswerArrives() {
        XCTAssertNil(HomeUpcomingEvents.items(registered: nil, nearby: nil, now: now))
    }

    func testEmptyStateOnlyWhenBothCallsAnsweredWithNothing() throws {
        XCTAssertEqual(HomeUpcomingEvents.items(registered: [], nearby: [], now: now)?.count, 0, "les deux listes vides : état vide")
        XCTAssertNil(HomeUpcomingEvents.items(registered: [], nearby: nil, now: now), "appel des proches en échec ou en attente : rien")
        XCTAssertNil(HomeUpcomingEvents.items(registered: nil, nearby: [], now: now))
        let onlyPast = [try event(1, start: day(2), end: day(2, hour: 12))]
        XCTAssertEqual(HomeUpcomingEvents.items(registered: onlyPast, nearby: [], now: now)?.count, 0, "que du passé : état vide")
    }

    func testOneFailingCallStillShowsTheOtherOne() throws {
        let registered = [try event(1, start: day(15))]
        XCTAssertEqual(ids(try XCTUnwrap(HomeUpcomingEvents.items(registered: registered, nearby: nil, now: now))), [1])
        XCTAssertEqual(ids(try XCTUnwrap(HomeUpcomingEvents.items(registered: nil, nearby: registered, now: now))), [1])
    }

    // MARK: - Date courte

    private let paris = TimeZone(identifier: "Europe/Paris")!

    func testShortDateInFrench() {
        // Jeudi 11 décembre 2025, 17 h UTC = 18 h à Paris.
        let thursday = Date(timeIntervalSince1970: 1_765_472_400)
        XCTAssertEqual(HomeUpcomingEvents.shortDate(thursday, locale: Locale(identifier: "fr_FR"), timeZone: paris), "Jeu. 11 déc. à 18 h")
    }

    func testShortDateWithMinutesInFrench() {
        let withMinutes = Date(timeIntervalSince1970: 1_765_474_200)    // 18 h 30 à Paris
        XCTAssertEqual(HomeUpcomingEvents.shortDate(withMinutes, locale: Locale(identifier: "fr_FR"), timeZone: paris), "Jeu. 11 déc. à 18 h 30")
    }

    func testShortDateInEnglish() {
        let thursday = Date(timeIntervalSince1970: 1_765_472_400)
        let text = HomeUpcomingEvents.shortDate(thursday, locale: Locale(identifier: "en_US"), timeZone: paris)
        XCTAssertTrue(text.hasPrefix("Thu, Dec 11 at 6:00"), text)
    }
}
