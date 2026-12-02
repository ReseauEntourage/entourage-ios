import XCTest
@testable import entourage

/// EN-9895 : ordre des étapes de l'onboarding amélioré (Intérêts → Catégories → Involvements → Disponibilités).
final class EnhancedOnboardingFlowTests: XCTestCase {

    private typealias Flow = EnhancedOnboardingFlow

    private func next(_ mode: EnhancedOnboardingMode, asso: Bool = false, isolated: Bool = false) -> Flow.Step {
        Flow.next(after: mode, isAssociation: asso, isIsolated: isolated)
    }

    // MARK: - Avancer

    func testStandardUserStartsOnInterests() {
        XCTAssertEqual(Flow.initialMode(isAssociation: false), .interest)
    }

    func testStandardUserOrder() {
        XCTAssertEqual(next(.interest), .show(.concern))
        XCTAssertEqual(next(.concern), .show(.involvement))
        XCTAssertEqual(next(.involvement), .show(.choiceDisponibility))
        XCTAssertEqual(next(.choiceDisponibility), .save)
    }

    func testIsolatedUserSavesAtTheEndOfInvolvements() {
        XCTAssertEqual(next(.interest, isolated: true), .show(.concern))
        XCTAssertEqual(next(.concern, isolated: true), .show(.involvement))
        XCTAssertEqual(next(.involvement, isolated: true), .save)
    }

    func testAssociationOrderIsUnchanged() {
        XCTAssertEqual(Flow.initialMode(isAssociation: true), .involvement)
        XCTAssertEqual(next(.involvement, asso: true), .show(.interest))
        XCTAssertEqual(next(.interest, asso: true), .saveThenShow(.associationPresentation))
        XCTAssertEqual(next(.associationPresentation, asso: true), .validateAssociation)
    }

    // MARK: - Reculer

    func testStandardUserBackNavigation() {
        XCTAssertNil(Flow.previous(before: .interest, isAssociation: false))
        XCTAssertEqual(Flow.previous(before: .concern, isAssociation: false), .interest)
        XCTAssertEqual(Flow.previous(before: .involvement, isAssociation: false), .concern)
        XCTAssertEqual(Flow.previous(before: .choiceDisponibility, isAssociation: false), .involvement)
    }

    func testAssociationBackNavigationIsUnchanged() {
        XCTAssertNil(Flow.previous(before: .involvement, isAssociation: true))
        XCTAssertEqual(Flow.previous(before: .interest, isAssociation: true), .involvement)
        XCTAssertEqual(Flow.previous(before: .associationPresentation, isAssociation: true), .interest)
    }

    func testBackThenNextComesBackToTheSameStep() {
        for mode in [EnhancedOnboardingMode.concern, .involvement, .choiceDisponibility] {
            let previous = Flow.previous(before: mode, isAssociation: false)!
            XCTAssertEqual(next(previous), .show(mode))
        }
    }

    // MARK: - Dernière étape

    func testLastStep() {
        XCTAssertTrue(Flow.isLastStep(.choiceDisponibility, isAssociation: false, isIsolated: false))
        XCTAssertFalse(Flow.isLastStep(.involvement, isAssociation: false, isIsolated: false))
        XCTAssertTrue(Flow.isLastStep(.involvement, isAssociation: false, isIsolated: true))
        XCTAssertFalse(Flow.isLastStep(.concern, isAssociation: false, isIsolated: true))
        XCTAssertTrue(Flow.isLastStep(.associationPresentation, isAssociation: true, isIsolated: false))
        XCTAssertFalse(Flow.isLastStep(.interest, isAssociation: true, isIsolated: false))
    }

    // MARK: - Profil précaire

    func testPrecaireFromPreferenceOrGoal() {
        let config = EnhancedOnboardingConfiguration.shared
        let savedPreference = config.preference
        let savedUser = UserDefaults.currentUser
        defer { config.preference = savedPreference; UserDefaults.currentUser = savedUser }

        var user = User()
        user.sid = 1
        user.uuid = "flow-test"
        user.token = "t"

        config.preference = ""
        user.goal = "offer_help"
        UserDefaults.currentUser = user
        XCTAssertFalse(config.isPrecaire)

        config.preference = "contribution"
        XCTAssertTrue(config.isPrecaire)

        config.preference = ""
        user.goal = "ask_for_help"
        UserDefaults.currentUser = user
        XCTAssertTrue(config.isPrecaire)
    }
}
