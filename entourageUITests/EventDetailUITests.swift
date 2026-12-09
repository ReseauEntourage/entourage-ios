import XCTest

/// Page d'un événement en SwiftUI (improve-event-journey) sur le faux backend : visiteur, inscrit, organisateur.
/// On y arrive par la zone « Autres » de la home (événement 701), dont le rôle est fixé par `UITEST_EVENT_ROLE`.
/// Une capture par étape.
final class EventDetailUITests: UITestCase {

    private let welcomeDone = [
        "onboarding.resource.welcome_watched_skipped", "onboarding.neighborhood.national_skipped",
        "onboarding.outing.webinar_or_first_steps_skipped", "onboarding.outing.papotages_skipped"
    ]

    private func openEvent(role: String) {
        launchApp(events: welcomeDone, suggestions: "full", environment: ["UITEST_EVENT_ROLE": role])
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20), "La barre d'onglets doit s'afficher")
        let row = app.descendants(matching: .any)["suggestion_explorer_others-outing-701"].firstMatch
        var tries = 0
        while !(row.exists && row.isHittable) && tries < 6 {
            app.swipeUp()
            tries += 1
        }
        XCTAssertTrue(row.exists && row.isHittable, "Ligne de l'événement 701 hors écran")
        row.tap()
        XCTAssertTrue(app.buttons["event_detail_primary_button"].waitForExistence(timeout: 15), "Le bouton du bas doit s'afficher")
    }

    private func element(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }

    private func scrollTo(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        var tries = 0
        while !(element.exists && element.isHittable) && tries < 8 {
            app.swipeUp()
            tries += 1
        }
        XCTAssertTrue(element.exists && element.isHittable, "Élément hors écran : \(element)", file: file, line: line)
    }

    // MARK: - Visiteur

    func testVisitorSeesGuaranteeSheetsAndJoinButton() {
        openEvent(role: "visitor")
        XCTAssertEqual(app.buttons["event_detail_primary_button"].label, "Participer et rejoindre la discussion")
        XCTAssertTrue(element("event_detail_write").exists, "« Écrire » à côté de l'organisateur")
        XCTAssertFalse(element("event_detail_discussion").exists, "Pas de carte de discussion avant l'inscription")
        screenshot("Page visiteur", settle: 1)

        scrollTo(element("event_detail_first_time_link"))
        XCTAssertTrue(app.staticTexts["La garantie conviviale"].exists, "Bloc de garantie")
        XCTAssertTrue(element("event_detail_contact_organizer").exists, "« Contacter l'organisateur »")
        scrollTo(element("event_detail_sheet_going-alone"))
        XCTAssertTrue(app.staticTexts["Bon à savoir"].exists, "Bloc « Bon à savoir »")
        screenshot("Garantie et fiches")
    }

    func testVisitorOpensASheetAndComesBack() {
        openEvent(role: "visitor")
        scrollTo(element("event_detail_sheet_welcome"))
        element("event_detail_sheet_welcome").tap()
        XCTAssertTrue(app.staticTexts["Vous êtes bienvenu·e"].firstMatch.waitForExistence(timeout: 5), "Titre de la fiche")
        XCTAssertTrue(app.buttons["event_sheet_back_to_event"].exists, "Bouton « Retour à l'événement »")
        screenshot("Fiche Vous êtes bienvenu·e", settle: 0.5)
        app.buttons["event_sheet_back_to_event"].tap()
        XCTAssertTrue(app.buttons["event_detail_primary_button"].waitForExistence(timeout: 5), "Retour sur la page de l'événement")
        screenshot("Retour à l'événement")
    }

    func testVisitorWriteToOrganizerOpensAPrivateConversation() {
        openEvent(role: "visitor")
        element("event_detail_write").tap()
        waitForRequest("POST conversations")
        screenshot("Conversation avec l'organisateur", settle: 1.5)
    }

    func testVisitorJoinSendsTheRegistration() {
        openEvent(role: "visitor")
        app.buttons["event_detail_primary_button"].tap()
        // L'événement a des places limitées : la modale « Réservez votre place » passe d'abord (EN-9376).
        let request = app.buttons["Demander ma place"].firstMatch
        XCTAssertTrue(request.waitForExistence(timeout: 10), "Modale des places limitées")
        screenshot("Modale des places limitées", settle: 0.5)
        request.tap()
        waitForRequest("POST outings/701/users")
        screenshot("Inscription envoyée", settle: 1)
    }

    // MARK: - Inscrit

    func testMemberSeesDiscussionCardAndQuitButton() {
        openEvent(role: "member")
        XCTAssertEqual(app.buttons["event_detail_primary_button"].label, "Quitter l'événement")
        XCTAssertTrue(element("event_detail_discussion").exists, "Carte « Discussion de groupe »")
        XCTAssertFalse(element("event_detail_first_time_link").exists, "Pas de garantie d'accueil pour un inscrit")
        XCTAssertFalse(element("event_detail_contact_organizer").exists)
        screenshot("Page inscrit", settle: 1)

        scrollTo(element("event_detail_sheet_going-alone"))
        screenshot("Fiches de l'inscrit")
    }

    func testMemberQuitAsksForConfirmation() {
        openEvent(role: "member")
        app.buttons["event_detail_primary_button"].tap()
        screenshot("Confirmation de désinscription", settle: 1)
        XCTAssertTrue(requests(matching: "DELETE outings/701/users/1").isEmpty, "Rien n'est envoyé avant la confirmation")
    }

    // MARK: - Organisateur

    func testOrganizerHasNoGuaranteeNorWriteAndCanCancel() {
        openEvent(role: "organizer")
        XCTAssertEqual(app.buttons["event_detail_primary_button"].label, "Annuler l'événement")
        XCTAssertFalse(element("event_detail_write").exists, "Pas d'« Écrire » pour l'organisateur lui-même")
        XCTAssertFalse(element("event_detail_first_time_link").exists)
        XCTAssertFalse(element("event_detail_sheet_going-alone").exists, "Pas de « Bon à savoir » pour l'organisateur")
        screenshot("Page organisateur", settle: 1)
    }

    // MARK: - En-tête

    func testHeaderShareAndSettingsButtonsAreReachable() {
        openEvent(role: "member")
        XCTAssertTrue(element("event_detail_share").isHittable, "Partager est dans l'en-tête")
        XCTAssertTrue(element("event_detail_settings").isHittable, "Paramètres est dans l'en-tête")
        element("event_detail_settings").tap()
        screenshot("Paramètres de l'événement", settle: 1)
        XCTAssertFalse(app.staticTexts["Partager l'événement"].exists, "Le menu ⚙ ne propose plus « Partager »")
    }
}
