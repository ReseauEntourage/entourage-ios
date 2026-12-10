import XCTest
@testable import entourage

/// improve-event-journey : blocs visibles sur la page d'un événement selon le rôle et la date.
final class EventDetailVisibilityTests: XCTestCase {

    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        return calendar
    }()

    private func date(_ iso: String) -> Date {
        let formatter = ISO8601DateFormatter()
        return formatter.date(from: iso)!
    }

    func testRoleFromMembership() {
        XCTAssertEqual(EventViewerRole(isMember: false, isOrganizer: false), .visitor)
        XCTAssertEqual(EventViewerRole(isMember: true, isOrganizer: false), .participant)
        XCTAssertEqual(EventViewerRole(isMember: true, isOrganizer: true), .organizer)
        XCTAssertEqual(EventViewerRole(isMember: false, isOrganizer: true), .organizer)
    }

    func testVisitorSeesGuaranteeContactAndWrite() {
        let blocks = EventDetailVisibility.blocks(role: .visitor, eventEnd: date("2026-12-06T17:00:00+01:00"),
                                                  now: date("2026-12-01T10:00:00+01:00"), calendar: calendar)
        XCTAssertTrue(blocks.showsWelcomeGuarantee)
        XCTAssertTrue(blocks.showsContactOrganizer)
        XCTAssertTrue(blocks.showsWriteToOrganizer)
        XCTAssertFalse(blocks.showsBeforeTheEvent)
        XCTAssertTrue(blocks.showsGoodToKnow)
    }

    func testParticipantBeforeEventSeesBeforeTheEventInsteadOfGuarantee() {
        let blocks = EventDetailVisibility.blocks(role: .participant, eventEnd: date("2026-12-06T17:00:00+01:00"),
                                                  now: date("2026-12-04T10:00:00+01:00"), calendar: calendar)
        XCTAssertFalse(blocks.showsWelcomeGuarantee)
        // Retour d'Alex (10 décembre) : le lien de contact est dans « Avant l'événement ».
        XCTAssertTrue(blocks.showsContactOrganizer)
        XCTAssertTrue(blocks.showsWriteToOrganizer)
        XCTAssertTrue(blocks.showsBeforeTheEvent)
        XCTAssertTrue(blocks.showsGoodToKnow)
    }

    func testParticipantStillSeesBeforeTheEventLateOnTheEventDay() {
        let blocks = EventDetailVisibility.blocks(role: .participant, eventEnd: date("2026-12-06T17:00:00+01:00"),
                                                  now: date("2026-12-06T23:30:00+01:00"), calendar: calendar)
        XCTAssertTrue(blocks.showsBeforeTheEvent)
    }

    func testParticipantNoLongerSeesBeforeTheEventTheDayAfter() {
        let blocks = EventDetailVisibility.blocks(role: .participant, eventEnd: date("2026-12-06T17:00:00+01:00"),
                                                  now: date("2026-12-07T08:00:00+01:00"), calendar: calendar)
        XCTAssertFalse(blocks.showsBeforeTheEvent)
        XCTAssertFalse(blocks.showsWelcomeGuarantee)
    }

    /// Décision du PM : une fois l'événement passé, le participant n'a plus « Bon à savoir », ni « Se désinscrire »,
    /// ni « Quitter l'événement » ; « Écrire » reste.
    func testParticipantAfterTheEventHasNoGoodToKnowNoLeaving() {
        let after = date("2026-12-07T08:00:00+01:00")
        let blocks = EventDetailVisibility.blocks(role: .participant, eventEnd: date("2026-12-06T17:00:00+01:00"),
                                                  now: after, calendar: calendar)
        XCTAssertFalse(blocks.showsGoodToKnow)
        XCTAssertFalse(blocks.allowsLeaving)
        XCTAssertTrue(blocks.showsWriteToOrganizer)
    }

    func testParticipantBeforeTheEventCanLeave() {
        let blocks = EventDetailVisibility.blocks(role: .participant, eventEnd: date("2026-12-06T17:00:00+01:00"),
                                                  now: date("2026-12-04T10:00:00+01:00"), calendar: calendar)
        XCTAssertTrue(blocks.allowsLeaving)
    }

    func testVisitorAfterTheEventHasNoGoodToKnowNoContactButStillCanWrite() {
        let blocks = EventDetailVisibility.blocks(role: .visitor, eventEnd: date("2026-12-06T17:00:00+01:00"),
                                                  now: date("2026-12-07T08:00:00+01:00"), calendar: calendar)
        XCTAssertFalse(blocks.showsGoodToKnow)
        XCTAssertFalse(blocks.showsContactOrganizer)
        XCTAssertTrue(blocks.showsWriteToOrganizer)
    }

    func testParticipantWithoutEndDateKeepsBeforeTheEvent() {
        let blocks = EventDetailVisibility.blocks(role: .participant, eventEnd: nil,
                                                  now: date("2026-12-07T08:00:00+01:00"), calendar: calendar)
        XCTAssertTrue(blocks.showsBeforeTheEvent)
    }

    func testOrganizerSeesNoParticipantBlock() {
        let blocks = EventDetailVisibility.blocks(role: .organizer, eventEnd: date("2026-12-06T17:00:00+01:00"),
                                                  now: date("2026-12-04T10:00:00+01:00"), calendar: calendar)
        XCTAssertEqual(blocks, EventDetailBlocks())
    }

    func testOrganizerInitialsFromTheDisplayName() {
        XCTAssertEqual(EventDetailViewModel.initials(of: "Marie D."), "MD")
        XCTAssertEqual(EventDetailViewModel.initials(of: "alex"), "A")
        XCTAssertEqual(EventDetailViewModel.initials(of: "Jean-Paul Martin"), "JP")
        XCTAssertEqual(EventDetailViewModel.initials(of: "  éloïse  l. "), "ÉL")
        XCTAssertEqual(EventDetailViewModel.initials(of: ""), "")
    }
}
