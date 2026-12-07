import XCTest

/// Écran de fin de l'onboarding amélioré sur le `StubBackend` (EN-9894 écran « événements », EN-9896 priorité).
/// L'app démarre directement sur cet écran (`UITEST_ONBOARDING=end`), avec les involvements du scénario.
final class OnboardingEndUITests: UITestCase {

    private func launchEnd(involvements: String, interests: String = "", outings: String, profile: String = "riverain") {
        launchApp(environment: [
            "UITEST_ONBOARDING": "end",
            "UITEST_ONBOARDING_PROFILE": profile,
            "UITEST_ONBOARDING_INVOLVEMENTS": involvements,
            "UITEST_ONBOARDING_INTERESTS": interests,
            "UITEST_OUTINGS": outings
        ])
    }

    private func element(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }

    private var eventCards: [XCUIElement] {
        [801, 802, 803].map { element("onboarding_outings_end_event_\($0)") }
    }

    private func assertOutingsScreen(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.staticTexts["Des activités conviviales vous attendent !"].waitForExistence(timeout: 15), "Titre de l'écran événements", file: file, line: line)
        XCTAssertTrue(app.staticTexts["Des moments simples, en présentiel ou en ligne. Pour vivre des rencontres d'égal à égal."].exists, file: file, line: line)
        XCTAssertFalse(element("onboarding_outings_end_badge").exists, "Plus de badge sur la photo", file: file, line: line)
        XCTAssertTrue(element("onboarding_outings_end_close").exists, "Croix de fermeture sur la photo", file: file, line: line)
        XCTAssertTrue(app.buttons["Voir tous les événements"].exists, file: file, line: line)
        XCTAssertTrue(app.buttons["Aller à la page d'accueil"].exists, "Lien vers l'accueil visible avec des événements", file: file, line: line)
    }

    private func getOutings() -> [UITestCase.SentRequest] { requests(matching: "GET outings") }

    /// Listes « découvrir » chargées par l'onglet Événements : les `GET outings` envoyés après sa liste « mes événements ».
    private var eventsTabOutings: [UITestCase.SentRequest] {
        let all = sentRequests
        guard let tab = all.firstIndex(where: { $0.signature == "GET users/me/outings" }) else { return [] }
        return all[(tab + 1)...].filter { $0.signature == "GET outings" }
    }

    private func waitForEventsTabList() {
        let deadline = Date().addingTimeInterval(20)
        while eventsTabOutings.isEmpty && Date() < deadline { RunLoop.current.run(until: Date().addingTimeInterval(0.3)) }
        XCTAssertFalse(eventsTabOutings.isEmpty, "L'onglet Événements doit charger sa liste. Requêtes : \(sentRequests.map(\.signature))")
    }

    // MARK: - Écran événements

    /// EN-9896 : outings + both_actions (riverain) → l'écran événements ; EN-9894 : cards, présentiel et en ligne.
    func testOutingsAndBothActionsShowEventCards() {
        launchEnd(involvements: "both_actions,outings", interests: "sport", outings: "interests")
        assertOutingsScreen()
        screenshot("Écran événements : illustration, titre et cards")

        XCTAssertTrue(eventCards.allSatisfy { $0.waitForExistence(timeout: 5) }, "Une card par événement")
        XCTAssertTrue(element("onboarding_outings_end_event_802").label.contains("En ligne"), "L'événement en ligne porte le repère « En ligne »")
        XCTAssertFalse(element("onboarding_outings_end_event_801").label.contains("En ligne"))
        XCTAssertFalse(app.buttons["Faire ma première action solidaire"].exists, "Pas le CTA both_actions")

        // Un seul appel : les cards viennent de la liste qui sert au choix de l'écran (première page filtrée par intérêts).
        XCTAssertEqual(getOutings().count, 1, "Requêtes envoyées : \(sentRequests.map(\.signature))")
        XCTAssertTrue(getOutings()[0].query.contains("interest_list=sport"), getOutings()[0].query)
    }

    /// Le bouton principal ouvre l'onglet Événements sans filtre : la liste complète, pas les intérêts choisis.
    func testMainButtonOpensEventsTabUnfiltered() {
        launchEnd(involvements: "outings", interests: "sport,jeux", outings: "interests")
        assertOutingsScreen()
        step("Tap sur « Voir tous les événements »", settle: 2) { app.buttons["Voir tous les événements"].tap() }
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20), "Retour sur l'app principale")

        waitForEventsTabList()
        XCTAssertFalse(eventsTabOutings.contains { $0.query.contains("interest_list") }, "L'onglet Événements ne doit pas filtrer : \(eventsTabOutings.map(\.query))")
    }

    /// Un tap sur une card ouvre la fiche de l'événement par-dessus l'écran de fin, sans fermer l'onboarding.
    func testTappingACardOpensEventDetail() {
        launchEnd(involvements: "outings", interests: "sport", outings: "interests")
        assertOutingsScreen()
        XCTAssertTrue(element("onboarding_outings_end_event_801").waitForExistence(timeout: 5))
        step("Tap sur une card", settle: 2) { element("onboarding_outings_end_event_801").tap() }

        let deadline = Date().addingTimeInterval(15)
        while Date() < deadline, !sentRequests.contains(where: { $0.signature == "GET outings/801" }) {
            RunLoop.current.run(until: Date().addingTimeInterval(0.5))
        }
        XCTAssertTrue(sentRequests.contains { $0.signature == "GET outings/801" }, "La fiche de l'événement 801 est chargée : \(sentRequests.map(\.signature))")
        XCTAssertFalse(app.tabBars.firstMatch.exists, "L'onboarding reste ouvert : seuls le lien d'accueil et la croix ramènent à la home")
        XCTAssertTrue(eventsTabOutings.isEmpty, "La liste filtrée ne s'ouvre pas : \(sentRequests.map(\.signature))")
    }

    func testCloseButtonGoesHomeWithoutAnyCta() {
        launchEnd(involvements: "outings", interests: "sport", outings: "interests")
        assertOutingsScreen()
        step("Tap sur la croix", settle: 2) { element("onboarding_outings_end_close").tap() }
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20), "Retour à l'accueil")
        RunLoop.current.run(until: Date().addingTimeInterval(3))
        XCTAssertTrue(eventsTabOutings.isEmpty, "L'onglet Événements ne doit pas s'ouvrir : \(sentRequests.map(\.signature))")
    }

    func testLaterGoesHomeWithoutAnyCta() {
        launchEnd(involvements: "outings", interests: "sport", outings: "interests")
        assertOutingsScreen()
        step("Tap sur « Aller à la page d'accueil »", settle: 2) { app.buttons["Aller à la page d'accueil"].tap() }
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20), "Retour à l'accueil")
        RunLoop.current.run(until: Date().addingTimeInterval(3))
        XCTAssertTrue(eventsTabOutings.isEmpty, "L'onglet Événements ne doit pas s'ouvrir : \(sentRequests.map(\.signature))")
    }

    // MARK: - Pagination

    /// Plus de 10 événements : la première page s'affiche, les pages suivantes s'ajoutent jusqu'à une page incomplète.
    func testEventCardsFromAllPagesAreShown() {
        launchEnd(involvements: "outings", interests: "sport", outings: "many")
        XCTAssertTrue(app.staticTexts["Des activités conviviales vous attendent !"].waitForExistence(timeout: 15))
        let first = element("onboarding_outings_end_event_811")
        let lastOfFirstPage = element("onboarding_outings_end_event_820")
        let secondPage = [821, 822].map { element("onboarding_outings_end_event_\($0)") }
        XCTAssertTrue(first.waitForExistence(timeout: 5), "Première card de la page 1")
        XCTAssertTrue(lastOfFirstPage.waitForExistence(timeout: 5), "Dernière card de la page 1")
        XCTAssertTrue(secondPage.allSatisfy { $0.waitForExistence(timeout: 10) }, "Les cards de la page 2 finissent par apparaître")
        screenshot("Plus de 10 événements : toutes les pages")

        let pages = getOutings().map(\.query)
        XCTAssertEqual(pages.count, 2, "Deux pages demandées, pas de troisième après une page incomplète : \(pages)")
        XCTAssertTrue(pages[0].contains("page=1"), pages[0])
        XCTAssertTrue(pages[1].contains("page=2"), pages[1])
        XCTAssertTrue(pages.allSatisfy { $0.contains("interest_list=sport") }, "Chaque page garde le filtre d'intérêts : \(pages)")
    }

    // MARK: - Repli et absence d'événement

    /// Les intérêts ne donnent rien : on retombe sur toute la zone, et l'onglet Événements ne s'ouvre pas pré-filtré.
    func testFallsBackToWholeZoneWhenInterestsMatchNothing() {
        launchEnd(involvements: "outings", interests: "sport", outings: "zone_only")
        assertOutingsScreen()
        XCTAssertTrue(eventCards.allSatisfy { $0.waitForExistence(timeout: 5) })
        screenshot("Repli sur toute la zone")
        let calls = getOutings()
        XCTAssertEqual(calls.count, 2, "Requêtes : \(calls.map(\.query))")
        XCTAssertTrue(calls[0].query.contains("interest_list=sport"))
        XCTAssertFalse(calls[1].query.contains("interest_list"), calls[1].query)

        app.buttons["Voir tous les événements"].tap()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        waitForEventsTabList()
        XCTAssertFalse(eventsTabOutings.contains { $0.query.contains("interest_list") }, "L'onglet Événements ne doit pas filtrer : \(eventsTabOutings.map(\.query))")
    }

    // MARK: - Aucun événement

    func testNoEventKeepsTheCreateYourOwnScreen() {
        launchEnd(involvements: "outings", interests: "sport", outings: "none")
        XCTAssertTrue(app.staticTexts["Pas d’événements près de chez vous ? Créez le vôtre !"].waitForExistence(timeout: 15))
        XCTAssertFalse(element("onboarding_outings_end_close").exists)
        XCTAssertTrue(eventCards.allSatisfy { !$0.exists })
        screenshot("Aucun événement : « Créez le vôtre »")
    }

    // MARK: - Priorité et autres profils (hors périmètre inchangé)

    /// EN-9896 D5 : outings + both_actions sans aucun événement dans la zone → « Créez le vôtre », pas le CTA « coup de pouce ».
    func testOutingsAndBothActionsWithoutEventShowsNoEventScreen() {
        launchEnd(involvements: "both_actions,outings", interests: "sport", outings: "none")
        XCTAssertTrue(app.staticTexts["Pas d’événements près de chez vous ? Créez le vôtre !"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["Faire ma première action solidaire"].exists, "Pas le CTA both_actions")
        XCTAssertFalse(element("onboarding_outings_end_close").exists)
        XCTAssertTrue(eventCards.allSatisfy { !$0.exists })
        screenshot("outings + both_actions sans événement")
    }

    func testBothActionsAloneKeepsTheHelpScreen() {
        launchEnd(involvements: "both_actions", interests: "sport", outings: "interests")
        XCTAssertTrue(app.buttons["Faire ma première action solidaire"].waitForExistence(timeout: 15))
        XCTAssertFalse(element("onboarding_outings_end_close").exists)
        screenshot("both_actions seul")
    }

    /// Précaire : l'ordre historique est conservé (both_actions d'abord) et l'appel d'événements reste sauté.
    func testPrecaireKeepsBothActionsAndSkipsTheEventsCall() {
        launchEnd(involvements: "both_actions,outings", interests: "sport", outings: "interests", profile: "precaire")
        XCTAssertTrue(app.buttons["Faire ma première demande"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["Me le rappeler plus tard"].exists)
        XCTAssertTrue(getOutings().isEmpty, "Aucun appel d'événements pour un précaire : \(sentRequests.map(\.signature))")
        screenshot("Précaire both_actions + outings")
    }
}
