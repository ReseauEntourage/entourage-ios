import XCTest

/// Parcours d'inscription de l'onboarding amélioré (EN-9895) sur le `StubBackend` : l'app démarre sur l'écran d'accueil
/// de l'onboarding (`UITEST_ONBOARDING=intro`). Une capture par étape ; le corps du `PATCH users/me.json` fait foi.
final class OnboardingJourneyUITests: UITestCase {

    private let interestsTitle = "Mes centres d’intérêt"
    private let concernsRiverain = "Comment souhaitez-vous aider ?"
    private let concernsPreca = "Quel type d'entraide vous intéresse ?"
    private let concernsSubtitle = "Choisissez les types d'entraide qui vous correspondent."
    private let involvementsTitle = "Comment souhaitez-vous agir au sein de la communauté Entourage ?"
    private let availabilityTitle = "Mes disponibilités"

    private func launchJourney(profile: String) {
        launchApp(environment: [
            "UITEST_ONBOARDING": "intro",
            "UITEST_ONBOARDING_PROFILE": profile,
            "UITEST_OUTINGS": "interests"
        ])
        XCTAssertTrue(app.buttons["Commencer"].waitForExistence(timeout: 20), "Écran d'accueil de l'onboarding")
    }

    private func text(_ label: String) -> XCUIElement { app.staticTexts[label] }

    /// Les libellés des choix portent un complément (« Temps de partage (Café, activité…) ») : on cherche par début.
    private func choice(_ prefix: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    private func expect(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(text(label).waitForExistence(timeout: 10), "Écran attendu : « \(label) »", file: file, line: line)
    }

    private func next(_ title: String = "Suivant") {
        let button = app.buttons[title]
        XCTAssertTrue(button.waitForExistence(timeout: 5), "Bouton « \(title) »")
        button.tap()
    }

    private func savedChoices() -> [String: Any]? {
        guard let request = waitForRequest("PATCH users/me.json") else { return nil }
        return request.body["user"] as? [String: Any]
    }

    func testRiverainJourneyFollowsTheNewOrder() {
        launchJourney(profile: "riverain")
        step("Accueil de l'onboarding : Commencer") { app.buttons["Commencer"].tap() }

        expect(interestsTitle)
        XCTAssertFalse(text(involvementsTitle).exists, "Les involvements ne sont plus la première étape")
        step("Centres d'intérêt : Sport") { choice("Sport").tap() }
        step("Centres d'intérêt : Suivant") { next() }

        expect(concernsRiverain)
        XCTAssertTrue(text(concernsSubtitle).exists)
        step("Catégories d'entraide : Temps de partage") { choice("Temps de partage").tap() }
        step("Catégories d'entraide : Suivant") { next() }

        expect(involvementsTitle)
        step("Involvements : événements") { choice("Participer à des événements de convivialité").tap() }
        step("Involvements : coup de pouce") { choice("Donner ou solliciter un coup de pouce").tap() }
        step("Involvements : Suivant") { next() }

        expect(availabilityTitle)
        step("Disponibilités : Terminer") { next("Terminer") }

        let choices = savedChoices()
        XCTAssertEqual(choices?["interests"] as? [String], ["sport"])
        XCTAssertEqual(choices?["concerns"] as? [String], ["sharing_time"], "Les catégories sont toujours envoyées")
        XCTAssertEqual(Set(choices?["involvements"] as? [String] ?? []), ["outings", "both_actions"])

        // EN-9896 : outings + both_actions → l'écran événements.
        expect("Des activités conviviales vous attendent !")
        screenshot("Écran de fin : événements")
    }

    func testBackNavigationFollowsTheNewOrder() {
        launchJourney(profile: "riverain")
        app.buttons["Commencer"].tap()
        expect(interestsTitle)
        next(); expect(concernsRiverain)
        next(); expect(involvementsTitle)
        next(); expect(availabilityTitle)

        // Le bouton retour est la première cellule de la liste.
        for previous in [involvementsTitle, concernsRiverain, interestsTitle] {
            step("Retour vers « \(previous) »") { app.tables.cells.element(boundBy: 0).tap() }
            expect(previous)
        }
    }

    func testPrecaireWordingForIsolatedUserWhoSavesAfterInvolvements() {
        launchJourney(profile: "isolated")
        app.buttons["Commencer"].tap()
        expect(interestsTitle); next()

        expect(concernsPreca)
        XCTAssertTrue(text(concernsSubtitle).exists)
        XCTAssertFalse(text(concernsRiverain).exists)
        screenshot("Catégories d'entraide : titre précaire")
        step("Catégories d'entraide : Services") { choice("Propositions de services").tap() }
        next()

        expect(involvementsTitle)
        step("Involvements : Terminer (pas de disponibilités)") { next("Terminer") }
        XCTAssertFalse(text(availabilityTitle).exists)
        let choices = savedChoices()
        XCTAssertEqual(choices?["concerns"] as? [String], ["services"])
    }

    func testPrecairePreferenceUsesTheSameWording() {
        launchJourney(profile: "precaire")
        app.buttons["Commencer"].tap()
        expect(interestsTitle); next()
        expect(concernsPreca)
    }

    /// Parcours Association : ordre historique (Involvements → Intérêts → présentation), sans étape catégories ni disponibilités.
    func testAssociationJourneyKeepsTheHistoricalOrder() {
        launchJourney(profile: "association")
        step("Accueil de l'onboarding : Commencer") { app.buttons["Commencer"].tap() }

        expect(involvementsTitle)
        XCTAssertFalse(text(interestsTitle).exists, "Les involvements restent la première étape")
        step("Involvements : relayer les événements") { choice("Relayer vos événements").tap() }
        step("Involvements : Suivant") { next() }

        expect(interestsTitle)
        XCTAssertFalse(text(concernsRiverain).exists, "Pas d'étape catégories pour une association")
        XCTAssertFalse(text(concernsPreca).exists)
        step("Centres d'intérêt : Sport") { choice("Sport").tap() }
        step("Centres d'intérêt : Suivant") { next() }

        expect("Présentez votre association à la communauté")
        XCTAssertFalse(text(availabilityTitle).exists, "Pas de disponibilités pour une association")
        screenshot("Présentation de l'association")

        let choices = savedChoices()
        XCTAssertEqual(choices?["interests"] as? [String], ["sport"])
        XCTAssertEqual(choices?["concerns"] as? [String], [], "Aucune catégorie n'est envoyée")
        XCTAssertEqual(choices?["involvements"] as? [String], [], "Les choix d'une association partent en orientations")
        XCTAssertEqual(choices?["orientations"] as? [String], ["share"])

        step("Présentation : Terminer", settle: 2) { next("Terminer") }
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20), "Retour sur l'app principale")
    }
}
