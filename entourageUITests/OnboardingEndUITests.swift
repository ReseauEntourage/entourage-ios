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

    /// L'onglet « Événements » de la barre d'onglets est celui qui est sélectionné.
    private var isEventsTabSelected: Bool { app.tabBars.firstMatch.exists && app.tabBars.buttons["Événements"].isSelected }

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
        XCTAssertTrue(isEventsTabSelected, "Le bouton principal ouvre l'onglet Événements")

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
        XCTAssertFalse(isEventsTabSelected, "La liste filtrée ne s'ouvre pas : \(sentRequests.map(\.signature))")
    }

    func testCloseButtonGoesHomeWithoutAnyCta() {
        launchEnd(involvements: "outings", interests: "sport", outings: "interests")
        assertOutingsScreen()
        step("Tap sur la croix", settle: 2) { element("onboarding_outings_end_close").tap() }
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20), "Retour à l'accueil")
        RunLoop.current.run(until: Date().addingTimeInterval(3))
        XCTAssertTrue(app.tabBars.buttons["Accueil"].isSelected, "On arrive sur l'accueil")
        XCTAssertFalse(isEventsTabSelected, "L'onglet Événements ne doit pas s'ouvrir : \(sentRequests.map(\.signature))")
    }

    func testLaterGoesHomeWithoutAnyCta() {
        launchEnd(involvements: "outings", interests: "sport", outings: "interests")
        assertOutingsScreen()
        step("Tap sur « Aller à la page d'accueil »", settle: 2) { app.buttons["Aller à la page d'accueil"].tap() }
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20), "Retour à l'accueil")
        RunLoop.current.run(until: Date().addingTimeInterval(3))
        XCTAssertTrue(app.tabBars.buttons["Accueil"].isSelected, "On arrive sur l'accueil")
        XCTAssertFalse(isEventsTabSelected, "L'onglet Événements ne doit pas s'ouvrir : \(sentRequests.map(\.signature))")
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

    /// EN-9896 : le précaire suit la même priorité que les autres profils (outings avant both_actions) et voit les événements.
    func testPrecaireWithOutingsAndBothActionsSeesTheEventsScreen() {
        launchEnd(involvements: "both_actions,outings", interests: "sport", outings: "interests", profile: "precaire")
        assertOutingsScreen()
        XCTAssertTrue(eventCards.allSatisfy { $0.waitForExistence(timeout: 5) }, "Une card par événement")
        XCTAssertFalse(app.buttons["Faire ma première demande"].exists, "Pas le CTA both_actions")
        XCTAssertEqual(getOutings().count, 1, "Les événements sont chargés pour un précaire : \(sentRequests.map(\.signature))")
        screenshot("Précaire outings + both_actions : écran événements")
    }

    /// Précaire sans outings : both_actions inchangé (« Faire ma première demande », « Me le rappeler plus tard »).
    func testPrecaireWithBothActionsOnlyKeepsTheHelpScreen() {
        launchEnd(involvements: "both_actions", interests: "sport", outings: "interests", profile: "precaire")
        XCTAssertTrue(app.buttons["Faire ma première demande"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["Me le rappeler plus tard"].exists)
        XCTAssertFalse(element("onboarding_outings_end_close").exists)
        screenshot("Précaire both_actions seul")
    }

    // MARK: - Matrice : type d'inscrit × configuration de l'écran de fin
    //
    // Les types d'inscrit qui arrivent sur cet écran (riverain = offrir de l'aide, isolé et précaire = demander de l'aide ;
    // l'association n'y passe jamais : son parcours se termine par la présentation de l'association, voir OnboardingJourneyUITests)
    // × les configurations d'involvements et d'événements. Une capture par cellule : test-screenshots/Matrice_<type>_<configuration>/.

    private func assertEvents(_ shown: [Int], absent: [Int] = [], calls: Int, file: StaticString = #filePath, line: UInt = #line) {
        assertOutingsScreen(file: file, line: line)
        for id in shown { XCTAssertTrue(element("onboarding_outings_end_event_\(id)").waitForExistence(timeout: 8), "Card \(id)", file: file, line: line) }
        for id in absent { XCTAssertFalse(element("onboarding_outings_end_event_\(id)").exists, "La card \(id) ne doit pas apparaître", file: file, line: line) }
        XCTAssertEqual(getOutings().count, calls, "Appels GET outings : \(getOutings().map(\.query))", file: file, line: line)
        if !absent.isEmpty {
            // Repli plafonné : les 5 plus proches, du plus proche au plus lointain.
            let ys = shown.map { element("onboarding_outings_end_event_\($0)").frame.minY }
            XCTAssertEqual(ys, ys.sorted(), "Ordre par date croissante", file: file, line: line)
        }
    }

    private func assertNoEventScreen(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.staticTexts["Pas d’événements près de chez vous ? Créez le vôtre !"].waitForExistence(timeout: 15), file: file, line: line)
        XCTAssertFalse(element("onboarding_outings_end_close").exists, file: file, line: line)
        XCTAssertTrue(eventCards.allSatisfy { !$0.exists }, file: file, line: line)
    }

    /// Écran both_actions : un profil qui demande de l'aide (isolé, précaire) voit « Faire ma première demande » et « Me le rappeler plus tard » ;
    /// un profil qui offre (riverain, association) voit « Faire ma première action solidaire », sans lien de report.
    private func assertHelpScreen(asking: Bool, file: StaticString = #filePath, line: UInt = #line) {
        let cta = asking ? "Faire ma première demande" : "Faire ma première action solidaire"
        XCTAssertTrue(app.buttons[cta].waitForExistence(timeout: 15), "Écran both_actions : « \(cta) »", file: file, line: line)
        XCTAssertEqual(app.buttons["Me le rappeler plus tard"].exists, asking, "Lien de report réservé aux profils qui demandent de l'aide", file: file, line: line)
        XCTAssertFalse(element("onboarding_outings_end_close").exists, file: file, line: line)
    }

    private func assertTitle(_ title: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 15), "Titre « \(title) »", file: file, line: line)
        XCTAssertFalse(element("onboarding_outings_end_close").exists, file: file, line: line)
    }

    private func matrixCell(profile: String, involvements: String, outings: String, check: () -> Void) {
        launchEnd(involvements: involvements, interests: "sport", outings: outings, profile: profile)
        // Laisse le premier écran se charger avant de vérifier (le titre varie selon la cellule).
        _ = app.buttons.firstMatch.waitForExistence(timeout: 15)
        check()
        screenshot("Écran de fin", settle: 1)
    }

    func testMatrice_Riverain_OutingsAvecEvenementsDesInterets() {
        matrixCell(profile: "riverain", involvements: "outings", outings: "interests") { assertEvents([801, 802, 803], calls: 1) }
    }

    func testMatrice_Riverain_OutingsRepliZoneMoinsDe5() {
        matrixCell(profile: "riverain", involvements: "outings", outings: "zone_only") { assertEvents([801, 802, 803], calls: 2) }
    }

    func testMatrice_Riverain_OutingsRepliZonePlusDe5() {
        matrixCell(profile: "riverain", involvements: "outings", outings: "zone_many") { assertEvents([834, 832, 836, 837, 838], absent: [831, 833, 835], calls: 2) }
    }

    func testMatrice_Riverain_OutingsSansEvenement() {
        matrixCell(profile: "riverain", involvements: "outings", outings: "none") { assertNoEventScreen() }
    }

    func testMatrice_Riverain_OutingsEtBothActions() {
        matrixCell(profile: "riverain", involvements: "both_actions,outings", outings: "interests") { assertEvents([801, 802, 803], calls: 1); XCTAssertFalse(app.buttons["Faire ma première action solidaire"].exists || app.buttons["Faire ma première demande"].exists, "Pas le CTA both_actions") }
    }

    func testMatrice_Riverain_BothActionsSeul() {
        matrixCell(profile: "riverain", involvements: "both_actions", outings: "interests") { assertHelpScreen(asking: false) }
    }

    func testMatrice_Riverain_RessourcesSeules() {
        matrixCell(profile: "riverain", involvements: "resources", outings: "interests") { assertTitle("Vous êtes maintenant prêt(e) à vous engager !") }
    }

    func testMatrice_Riverain_GroupesSeuls() {
        matrixCell(profile: "riverain", involvements: "neighborhoods", outings: "interests") { assertTitle("C'est parti ! Présentez-vous à vos voisins") }
    }

    func testMatrice_Isole_OutingsAvecEvenementsDesInterets() {
        matrixCell(profile: "isolated", involvements: "outings", outings: "interests") { assertEvents([801, 802, 803], calls: 1) }
    }

    func testMatrice_Isole_OutingsRepliZoneMoinsDe5() {
        matrixCell(profile: "isolated", involvements: "outings", outings: "zone_only") { assertEvents([801, 802, 803], calls: 2) }
    }

    func testMatrice_Isole_OutingsRepliZonePlusDe5() {
        matrixCell(profile: "isolated", involvements: "outings", outings: "zone_many") { assertEvents([834, 832, 836, 837, 838], absent: [831, 833, 835], calls: 2) }
    }

    func testMatrice_Isole_OutingsSansEvenement() {
        matrixCell(profile: "isolated", involvements: "outings", outings: "none") { assertNoEventScreen() }
    }

    func testMatrice_Isole_OutingsEtBothActions() {
        matrixCell(profile: "isolated", involvements: "both_actions,outings", outings: "interests") { assertEvents([801, 802, 803], calls: 1); XCTAssertFalse(app.buttons["Faire ma première action solidaire"].exists || app.buttons["Faire ma première demande"].exists, "Pas le CTA both_actions") }
    }

    func testMatrice_Isole_BothActionsSeul() {
        matrixCell(profile: "isolated", involvements: "both_actions", outings: "interests") { assertHelpScreen(asking: true) }
    }

    func testMatrice_Isole_RessourcesSeules() {
        matrixCell(profile: "isolated", involvements: "resources", outings: "interests") { assertTitle("Vous êtes maintenant prêt(e) à vous engager !") }
    }

    func testMatrice_Isole_GroupesSeuls() {
        matrixCell(profile: "isolated", involvements: "neighborhoods", outings: "interests") { assertTitle("C'est parti ! Présentez-vous à vos voisins") }
    }

    func testMatrice_Precaire_OutingsAvecEvenementsDesInterets() {
        matrixCell(profile: "precaire", involvements: "outings", outings: "interests") { assertEvents([801, 802, 803], calls: 1) }
    }

    func testMatrice_Precaire_OutingsRepliZoneMoinsDe5() {
        matrixCell(profile: "precaire", involvements: "outings", outings: "zone_only") { assertEvents([801, 802, 803], calls: 2) }
    }

    func testMatrice_Precaire_OutingsRepliZonePlusDe5() {
        matrixCell(profile: "precaire", involvements: "outings", outings: "zone_many") { assertEvents([834, 832, 836, 837, 838], absent: [831, 833, 835], calls: 2) }
    }

    func testMatrice_Precaire_OutingsSansEvenement() {
        matrixCell(profile: "precaire", involvements: "outings", outings: "none") { assertNoEventScreen() }
    }

    func testMatrice_Precaire_OutingsEtBothActions() {
        matrixCell(profile: "precaire", involvements: "both_actions,outings", outings: "interests") { assertEvents([801, 802, 803], calls: 1); XCTAssertFalse(app.buttons["Faire ma première action solidaire"].exists || app.buttons["Faire ma première demande"].exists, "Pas le CTA both_actions") }
    }

    func testMatrice_Precaire_BothActionsSeul() {
        matrixCell(profile: "precaire", involvements: "both_actions", outings: "interests") { assertHelpScreen(asking: true) }
    }

    func testMatrice_Precaire_RessourcesSeules() {
        matrixCell(profile: "precaire", involvements: "resources", outings: "interests") { assertTitle("Vous êtes maintenant prêt(e) à vous engager !") }
    }

    func testMatrice_Precaire_GroupesSeuls() {
        matrixCell(profile: "precaire", involvements: "neighborhoods", outings: "interests") { assertTitle("C'est parti ! Présentez-vous à vos voisins") }
    }









    func testMatrice_Riverain_OutingsBothActionsEtRessources() {
        matrixCell(profile: "riverain", involvements: "resources,both_actions,outings", outings: "interests") { assertEvents([801, 802, 803], calls: 1) }
    }

    func testMatrice_Riverain_BothActionsEtRessources() {
        matrixCell(profile: "riverain", involvements: "resources,both_actions", outings: "interests") { assertHelpScreen(asking: false) }
    }

    func testMatrice_Isole_OutingsBothActionsEtRessources() {
        matrixCell(profile: "isolated", involvements: "resources,both_actions,outings", outings: "interests") { assertEvents([801, 802, 803], calls: 1) }
    }

    func testMatrice_Isole_BothActionsEtRessources() {
        matrixCell(profile: "isolated", involvements: "resources,both_actions", outings: "interests") { assertHelpScreen(asking: true) }
    }

    func testMatrice_Precaire_OutingsBothActionsEtRessources() {
        matrixCell(profile: "precaire", involvements: "resources,both_actions,outings", outings: "interests") { assertEvents([801, 802, 803], calls: 1) }
    }

    func testMatrice_Precaire_BothActionsEtRessources() {
        matrixCell(profile: "precaire", involvements: "resources,both_actions", outings: "interests") { assertHelpScreen(asking: true) }
    }
}
