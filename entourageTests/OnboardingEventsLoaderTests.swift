import XCTest
@testable import entourage

/// EN-9894 : chargement en trois temps des événements de l'écran de fin d'onboarding et pagination en arrière-plan.
final class OnboardingEventsLoaderTests: XCTestCase {

    private func events(_ count: Int, online: Bool = false, startingAt first: Int = 1) throws -> [Event] {
        try (first..<(first + count)).map {
            try JSONDecoder().decode(Event.self, from: Data(#"{"id": \#($0), "uuid": "u\#($0)", "uuid_v2": "v\#($0)", "status": "open", "title": "Événement \#($0)", "online": \#(online)}"#.utf8))
        }
    }

    private struct Call: Equatable {
        let page: Int
        let interests: [String]
    }

    /// Faux serveur : `responses[page]` pour les appels filtrés, `unfiltered[page]` sans filtre ; `nil` = erreur réseau.
    private func makeLoader(pageSize: Int = 3,
                            filtered: [Int: [Event]?] = [:],
                            unfiltered: [Int: [Event]?] = [:],
                            calls: @escaping (Call) -> Void) -> OnboardingEventsLoader {
        OnboardingEventsLoader(pageSize: pageSize) { page, interests, completion in
            calls(Call(page: page, interests: interests))
            let table = interests.isEmpty ? unfiltered : filtered
            completion(table[page] ?? [])
        }
    }

    private struct Result {
        var first: [Event]?
        var filteredByInterests: Bool?
        var next: [[Event]] = []
        var calls: [Call] = []
    }

    private func run(interests: [String], pageSize: Int = 3,
                     filtered: [Int: [Event]?] = [:], unfiltered: [Int: [Event]?] = [:]) -> Result {
        var result = Result()
        let loader = makeLoader(pageSize: pageSize, filtered: filtered, unfiltered: unfiltered) { result.calls.append($0) }
        loader.load(interests: interests, onFirstPage: { events, byInterests in
            result.first = events
            result.filteredByInterests = byInterests
        }, onNextPage: { result.next.append($0) })
        return result
    }

    func testInterestsMatchEventsOnFirstPageAndNoFallback() throws {
        let result = run(interests: ["sport"], filtered: [1: try events(2)])
        XCTAssertEqual(result.first?.count, 2)
        XCTAssertEqual(result.filteredByInterests, true)
        XCTAssertEqual(result.calls, [Call(page: 1, interests: ["sport"])])
    }

    func testEmptyInterestsAreLoadedOnceWithoutFilter() throws {
        let result = run(interests: [], unfiltered: [1: try events(2)])
        XCTAssertEqual(result.first?.count, 2)
        XCTAssertEqual(result.filteredByInterests, false)
        XCTAssertEqual(result.calls, [Call(page: 1, interests: [])])
    }

    func testEmptyInterestsAndNoEventsMeansNoEvent() {
        let result = run(interests: [])
        XCTAssertEqual(result.first?.count, 0)
        XCTAssertEqual(result.calls, [Call(page: 1, interests: [])])
    }

    func testFallsBackToWholeZoneWhenInterestsMatchNothing() throws {
        let result = run(interests: ["sport"], filtered: [1: []], unfiltered: [1: try events(2, online: true)])
        XCTAssertEqual(result.first?.count, 2)
        XCTAssertEqual(result.filteredByInterests, false)
        XCTAssertEqual(result.calls, [Call(page: 1, interests: ["sport"]), Call(page: 1, interests: [])])
    }

    func testFallsBackToWholeZoneWhenTheFilteredCallFails() throws {
        let result = run(interests: ["sport"], filtered: [1: nil], unfiltered: [1: try events(1)])
        XCTAssertEqual(result.first?.count, 1)
        XCTAssertEqual(result.filteredByInterests, false)
    }

    func testNoEventAnywhereMeansNoEvent() {
        let result = run(interests: ["sport", "jeux"], filtered: [1: []], unfiltered: [1: []])
        XCTAssertEqual(result.first?.count, 0)
        XCTAssertEqual(result.filteredByInterests, false)
        XCTAssertEqual(result.calls.count, 2)
    }

    func testNetworkErrorEverywhereMeansNoEvent() {
        let result = run(interests: ["sport"], filtered: [1: nil], unfiltered: [1: nil])
        XCTAssertEqual(result.first?.count, 0)
    }

    func testIncompleteFirstPageStopsPagination() throws {
        let result = run(interests: ["sport"], filtered: [1: try events(2)])
        XCTAssertTrue(result.next.isEmpty)
        XCTAssertEqual(result.calls.count, 1)
    }

    func testPaginationContinuesUntilAnIncompletePage() throws {
        let result = run(interests: ["sport"], filtered: [
            1: try events(3), 2: try events(3, startingAt: 4), 3: try events(1, startingAt: 7)
        ])
        XCTAssertEqual(result.first?.count, 3)
        XCTAssertEqual(result.next.map(\.count), [3, 1])
        XCTAssertEqual(result.calls.map(\.page), [1, 2, 3])
        XCTAssertTrue(result.calls.allSatisfy { $0.interests == ["sport"] })
    }

    func testPaginationStopsOnAnEmptyOrFailedPage() throws {
        let result = run(interests: ["sport"], filtered: [1: try events(3), 2: nil])
        XCTAssertTrue(result.next.isEmpty)
        XCTAssertEqual(result.calls.map(\.page), [1, 2])
    }

    /// Événements dont le numéro donne le jour de début (`id` = jour du mois de décembre 2026).
    private func datedEvents(_ days: [Int]) throws -> [Event] {
        try days.map {
            let day = String(format: "%02d", $0)
            return try JSONDecoder().decode(Event.self, from: Data(#"{"id": \#($0), "uuid": "u\#($0)", "uuid_v2": "v\#($0)", "status": "open", "title": "Événement \#($0)", "online": false, "metadata": {"starts_at": "2026-12-\#(day)T10:00:00.000+01:00"}}"#.utf8))
        }
    }

    func testFallbackKeepsTheFiveSoonestEventsAndLoadsNoMore() throws {
        let zone = try datedEvents([5, 1, 7, 3, 2, 6, 4])
        let result = run(interests: ["sport"], pageSize: 7, filtered: [1: []], unfiltered: [1: zone, 2: try datedEvents([8])])
        XCTAssertEqual(result.first?.map { $0.getMetadateStartDate().map { Calendar(identifier: .gregorian).component(.day, from: $0) } }, [1, 2, 3, 4, 5])
        XCTAssertEqual(result.filteredByInterests, false)
        XCTAssertTrue(result.next.isEmpty)
        XCTAssertEqual(result.calls, [Call(page: 1, interests: ["sport"]), Call(page: 1, interests: [])])
    }

    func testFallbackPutsEventsWithoutDateLast() throws {
        let zone = try events(1, startingAt: 9) + datedEvents([1, 2, 3, 4, 5])
        let result = run(interests: ["sport"], pageSize: 10, filtered: [1: []], unfiltered: [1: zone])
        XCTAssertEqual(result.first?.count, 5)
        XCTAssertTrue(result.first?.allSatisfy { $0.getMetadateStartDate() != nil } ?? false)
    }

    func testMatchingInterestsStayUnlimited() throws {
        let result = run(interests: ["sport"], filtered: [1: try events(3), 2: try events(3, startingAt: 4), 3: try events(2, startingAt: 7)])
        XCTAssertEqual((result.first?.count ?? 0) + result.next.reduce(0) { $0 + $1.count }, 8)
    }

    func testOnlineEventsCountLikeAnyOther() throws {
        let result = run(interests: [], unfiltered: [1: try events(1, online: true)])
        XCTAssertEqual(result.first?.count, 1)
        XCTAssertEqual(result.first?.first?.isOnline, true)
    }

    func testOnlineEventRowCarriesTheOnlineTag() throws {
        let online = try events(1, online: true)[0]
        let inPerson = try events(1, online: false)[0]
        XCTAssertTrue(OnboardingEventRowView.contextText(for: online).hasSuffix("onboarding_outings_end_online_tag".localized))
        XCTAssertFalse(OnboardingEventRowView.contextText(for: inPerson).contains("onboarding_outings_end_online_tag".localized))
    }
}
