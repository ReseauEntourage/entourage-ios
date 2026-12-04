import XCTest
@testable import entourage

/// EN-9896 : ordre de priorité de l'écran de fin d'onboarding (outings > both_actions > resources > neighborhoods).
final class OnboardingEndScreenResolverTests: XCTestCase {

    private func riverain(_ involvements: [String]?, haveEvents: Bool = true) -> OnboardingEndCategory? {
        OnboardingEndScreenResolver.resolve(involvements: involvements, isPreca: false, haveEvents: haveEvents)
    }

    private func preca(_ involvements: [String]?, haveEvents: Bool = true) -> OnboardingEndCategory? {
        OnboardingEndScreenResolver.resolve(involvements: involvements, isPreca: true, haveEvents: haveEvents)
    }

    func testOutingsAndBothActionsShowsOutings() {
        XCTAssertEqual(riverain(["both_actions", "outings"]), .event)
    }

    func testBothActionsAloneShowsBothActions() {
        XCTAssertEqual(riverain(["both_actions"]), .bothActions)
    }

    func testOutingsAloneShowsOutings() {
        XCTAssertEqual(riverain(["outings"]), .event)
    }

    func testOutingsBothActionsAndResourcesShowsOutings() {
        XCTAssertEqual(riverain(["resources", "both_actions", "outings"]), .event)
    }

    func testBothActionsAndResourcesShowsBothActions() {
        XCTAssertEqual(riverain(["resources", "both_actions"]), .bothActions)
    }

    func testResourcesAloneShowsResources() {
        XCTAssertEqual(riverain(["resources"]), .resources)
    }

    func testNeighborhoodsAloneShowsNeighborhoods() {
        XCTAssertEqual(riverain(["neighborhoods"]), .neighborhoods)
    }

    func testResourcesBeatsNeighborhoods() {
        XCTAssertEqual(riverain(["neighborhoods", "resources"]), .resources)
    }

    func testOutingsWithoutEventsShowsNoEventEvenWithBothActions() {
        XCTAssertEqual(riverain(["outings"], haveEvents: false), .noEvent)
        XCTAssertEqual(riverain(["outings", "both_actions"], haveEvents: false), .noEvent)
    }

    func testNoMatchingInvolvementKeepsDefaultScreen() {
        XCTAssertNil(riverain(nil))
        XCTAssertNil(riverain([]))
        XCTAssertNil(riverain(["pois", "solicitations"]))
    }

    func testPrecaireShowsOutingsFirstToo() {
        XCTAssertEqual(preca(["outings", "both_actions"]), .event)
        XCTAssertEqual(preca(["both_actions", "outings"], haveEvents: false), .noEvent)
        XCTAssertEqual(preca(["both_actions"]), .bothActions)
        XCTAssertEqual(preca(["outings"]), .event)
        XCTAssertEqual(preca(["outings"], haveEvents: false), .noEvent)
        XCTAssertEqual(preca(["resources", "outings"]), .event)
    }

    func testCategoryRawValuesMatchTheHomeRouting() {
        XCTAssertEqual(OnboardingEndCategory.bothActions.rawValue, "both_actions")
        XCTAssertEqual(OnboardingEndCategory.event.rawValue, "event")
        XCTAssertEqual(OnboardingEndCategory.noEvent.rawValue, "no_event")
    }
}
