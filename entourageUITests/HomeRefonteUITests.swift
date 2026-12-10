import XCTest

/// Refonte de l'accueil (épic EN-9937) sur le faux backend du `StubBackend` : section « Contenus à découvrir » avec son
/// lien « Voir tout » (EN-9940), parcours de bienvenue en carrousel avec la suggestion visible dessous (EN-9938), section
/// « Événements à venir » (EN-9939). Une capture par étape dans `test-screenshots/<scénario>/`.
final class HomeRefonteUITests: UITestCase {

    /// Les quatre étapes du parcours de bienvenue sont passées : il disparaît et l'accueil est « normal ».
    private let welcomeDone = [
        "onboarding.resource.welcome_watched_skipped", "onboarding.neighborhood.national_skipped",
        "onboarding.outing.webinar_or_first_steps_skipped", "onboarding.outing.papotages_skipped"
    ]

    // MARK: - Aides

    private func anyElement(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }

    private func text(_ label: String) -> XCUIElement { app.staticTexts[label] }

    private func waitForHome() {
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20), "La barre d'onglets doit s'afficher")
        waitForRequest("GET home/summary")
    }

    /// Fait défiler l'accueil jusqu'à ce que l'élément soit touchable.
    @discardableResult
    private func scrollToVisible(_ element: XCUIElement, maxSwipes: Int = 10,
                                 file: StaticString = #filePath, line: UInt = #line) -> Bool {
        var swipes = 0
        while !(element.exists && element.isHittable) && swipes < maxSwipes {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(element.exists && element.isHittable, "Élément hors écran : \(element)", file: file, line: line)
        return element.exists && element.isHittable
    }

    // MARK: - EN-9940 : « Contenus à découvrir » et « Voir tout »

    private var contentsTitle: XCUIElement { text("Contenus à découvrir") }
    private var seeAllContents: XCUIElement { app.buttons["home_see_all_contents"] }

    /// 4 contenus non lus (et un déjà lu) : 3 cartes seulement, « Voir tout » à droite du titre, qui ouvre la liste complète.
    func testContentsSectionShowsThreeContentsAndSeeAllOpensTheFullList() {
        launchApp(events: welcomeDone, environment: ["UITEST_PEDAGOS": "4"])
        waitForHome()

        XCTAssertTrue(contentsTitle.waitForExistence(timeout: 10), "Titre de la section")
        scrollToVisible(contentsTitle)
        scrollToVisible(text("Contenu à découvrir 3"))
        XCTAssertTrue(seeAllContents.exists, "« Voir tout » doit exister")
        screenshot("Section Contenus à découvrir avec Voir tout")

        // Trois contenus non lus, dans l'ordre de la liste ; ni le quatrième, ni le contenu déjà lu.
        XCTAssertTrue(text("Contenu à découvrir 1").exists)
        XCTAssertTrue(text("Contenu à découvrir 2").exists)
        XCTAssertTrue(text("Contenu à découvrir 3").exists)
        XCTAssertFalse(text("Contenu à découvrir 4").exists, "Seulement 3 contenus")
        XCTAssertFalse(text("Contenu déjà lu").exists, "Un contenu lu n'est pas proposé")
        // Plus de lien du bas
        XCTAssertFalse(app.staticTexts["Voir tous les contenus"].exists)
        XCTAssertFalse(app.staticTexts["Consulter tous les articles"].exists)

        // À droite du titre, sur la même ligne, avec une zone tactile d'au moins 44 pt.
        scrollToVisible(contentsTitle)
        let title = contentsTitle.frame
        let button = seeAllContents.frame
        XCTAssertGreaterThan(button.minX, title.midX, "« Voir tout » est à droite du titre")
        XCTAssertLessThan(abs(button.midY - title.midY), 12, "« Voir tout » est sur la ligne du titre")
        XCTAssertGreaterThanOrEqual(button.height, 44, "Zone tactile d'au moins 44 pt")
        XCTAssertGreaterThanOrEqual(button.width, 44, "Zone tactile d'au moins 44 pt")
        XCTAssertEqual(seeAllContents.label, "Voir tout")
        screenshot("Voir tout à droite du titre")

        step("Appui sur Voir tout") {
            seeAllContents.tap()
            XCTAssertTrue(text("Tout le contenu pédagogique").waitForExistence(timeout: 10), "La liste complète s'ouvre")
        }
        // La liste complète contient tous les contenus, lus ou non.
        XCTAssertTrue(text("Contenu déjà lu").waitForExistence(timeout: 5), "La liste complète montre aussi le contenu lu")
    }

    /// Un seul contenu non lu : la section et « Voir tout » restent affichés.
    func testSeeAllStaysWithASingleUnreadContent() {
        launchApp(events: welcomeDone, environment: ["UITEST_PEDAGOS": "1"])
        waitForHome()

        XCTAssertTrue(contentsTitle.waitForExistence(timeout: 10))
        scrollToVisible(text("Contenu à découvrir 1"))
        XCTAssertTrue(seeAllContents.exists, "« Voir tout » reste affiché avec un seul contenu")
        XCTAssertFalse(text("Contenu à découvrir 2").exists)
        screenshot("Un seul contenu non lu")
    }

    /// Échec (a) : tout est lu → ni section, ni titre, ni « Voir tout ».
    func testContentsSectionIsHiddenWhenEverythingIsRead() {
        launchApp(events: welcomeDone, environment: ["UITEST_PEDAGOS": "0"])
        waitForHome()
        waitForRequest("GET resources")
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))

        // Le bas de l'accueil (outils solidaires puis don) est atteint sans jamais croiser la section.
        for _ in 0..<4 { app.swipeUp() }
        XCTAssertFalse(contentsTitle.exists, "Pas de titre de section sans contenu non lu")
        XCTAssertFalse(seeAllContents.exists, "Pas de « Voir tout » sans contenu non lu")
        XCTAssertFalse(text("Contenu déjà lu").exists, "Le contenu lu n'est pas proposé")
        screenshot("Aucun contenu non lu")
    }

    // MARK: - EN-9938 : parcours de bienvenue en carrousel, suggestion visible dessous

    private var journey: WelcomeJourneyScreen { WelcomeJourneyScreen(app: app) }
    private var suggestionTitle: XCUIElement { text("Une idée de rencontre pour vous") }
    private var othersTitle: XCUIElement { text("D'autres occasions de se retrouver") }

    /// Carrousel horizontal : 4 cartes, une étape faite (sans bouton), la prochaine à bouton plein, les autres en contour,
    /// « Passer » sur la même ligne que chaque bouton, et la suggestion juste en dessous.
    func testWelcomeJourneyIsACarouselAndTheSuggestionStaysBelowIt() {
        launchApp(events: ["onboarding.resource.welcome_watched"], suggestions: "full")
        XCTAssertTrue(journey.waitUntilVisible(), "Le parcours de bienvenue doit s'afficher")
        XCTAssertTrue(suggestionTitle.waitForExistence(timeout: 20), "La suggestion s'affiche pendant le parcours")
        XCTAssertTrue(text("Votre parcours de bienvenue").exists)
        screenshot("Parcours en carrousel puis suggestion")

        // Carrousel : les 4 cartes existent, dans l'ordre, la dernière hors écran à droite.
        let cards = WelcomeJourneyScreen.Step.allCases.map { journey.card($0) }
        XCTAssertTrue(cards.allSatisfy { $0.exists }, "Les 4 cartes d'étape existent")
        XCTAssertTrue(journey.carousel.exists, "Carrousel horizontal")
        for (left, right) in zip(cards, cards.dropFirst()) {
            XCTAssertLessThan(left.frame.minX, right.frame.minX, "Les cartes se suivent de gauche à droite")
        }
        XCTAssertGreaterThan(cards[3].frame.minX, app.windows.firstMatch.frame.width, "La dernière carte est hors écran, à droite")

        // États : étape 1 terminée sans bouton ; les trois autres à faire.
        XCTAssertEqual(journey.state(of: .video), .done)
        XCTAssertFalse(journey.ctaButton(.video).exists, "Aucun bouton sur l'étape terminée")
        XCTAssertFalse(journey.skipButton(.video).exists)
        XCTAssertEqual(journey.progress.label, "1 étape faite sur 4")

        // Boutons : « Découvrir les groupes » (plein), puis deux boutons en contour ; « Passer » sur la même ligne.
        XCTAssertEqual(journey.ctaButton(.national).label, "Découvrir les groupes")
        let national = journey.ctaButton(.national).frame
        let nationalSkip = journey.skipButton(.national)
        XCTAssertEqual(nationalSkip.label, "Passer")
        XCTAssertLessThan(abs(nationalSkip.frame.midY - national.midY), 10, "« Passer » est sur la ligne du bouton")
        XCTAssertGreaterThan(nationalSkip.frame.minX, national.maxX - 1, "« Passer » est à droite du bouton")

        // La suggestion est juste sous le carrousel.
        XCTAssertGreaterThan(suggestionTitle.frame.minY, journey.carousel.frame.maxY - 1, "La suggestion est sous le carrousel")
        XCTAssertLessThan(suggestionTitle.frame.minY - journey.carousel.frame.maxY, 120, "Juste sous le carrousel")
        XCTAssertEqual(requests(matching: "GET next_steps/current").count, 1, "Le moteur est appelé pendant le parcours")

        step("Défilement du carrousel vers les dernières étapes") {
            journey.scrollTo(journey.ctaButton(.papotages))
            XCTAssertTrue(journey.ctaButton(.papotages).isHittable)
        }
        XCTAssertEqual(journey.ctaButton(.webinar).label, "Voir les prochaines dates")
        XCTAssertEqual(journey.ctaButton(.papotages).label, "Voir les événements")
    }

    /// Échec (d) : parcours affiché mais aucune suggestion : le carrousel seul, sans zone vide, puis la suite de l'accueil.
    func testWelcomeJourneyAloneWhenThereIsNoSuggestion() {
        launchApp(events: [])
        XCTAssertTrue(journey.waitUntilVisible())
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))

        XCTAssertFalse(suggestionTitle.exists, "Pas de zone de suggestion")
        XCTAssertFalse(othersTitle.exists, "Pas de zone « autres occasions »")
        screenshot("Carrousel seul, sans suggestion")

        // Rien de vide entre le carrousel et ce qui le suit (les outils solidaires).
        let tools = text("Vos outils solidaires")
        scrollToVisible(tools)
        screenshot("Suite de l'accueil juste après le carrousel")
        XCTAssertGreaterThan(tools.frame.minY, 0)
    }

    /// Échec (f) : étape passée et étape terminée sans bouton d'action, et carte qui grandit avec la police du système.
    func testSkippedAndDoneStepsHaveNoActionButtonAndCardsGrowWithTheSystemFont() {
        let events = ["onboarding.resource.welcome_watched", "onboarding.neighborhood.national_skipped"]

        launchApp(events: events)
        XCTAssertTrue(journey.waitUntilVisible())
        XCTAssertEqual(journey.state(of: .video), .done)
        XCTAssertEqual(journey.state(of: .national), .skipped)
        XCTAssertFalse(journey.ctaButton(.video).exists, "Étape terminée : pas de bouton")
        XCTAssertFalse(journey.ctaButton(.national).exists, "Étape passée : pas de bouton d'action")
        XCTAssertFalse(journey.skipButton(.national).exists, "Étape passée : pas de « Passer »")
        XCTAssertTrue(journey.redoButton(.national).exists, "Étape passée : « Découvrir cette étape »")
        XCTAssertEqual(journey.redoButton(.national).label, "Découvrir cette étape")
        screenshot("Étape terminée et étape passée")
        // Hauteur indicative de la carte : environ 150 pt (jusqu'à 190 pt avec 2 lignes de titre).
        let normalHeight = journey.card(.webinar).frame.height
        XCTAssertLessThanOrEqual(normalHeight, 190, "Carte compacte (cible : environ 150 pt)")
        XCTAssertGreaterThanOrEqual(normalHeight, 120)
        // Toutes les cartes ont la même hauteur.
        XCTAssertEqual(journey.card(.video).frame.height, normalHeight, accuracy: 1)
        app.terminate()

        launchApp(events: events, extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
        XCTAssertTrue(journey.waitUntilVisible())
        let largeHeight = journey.card(.webinar).frame.height
        screenshot("Police système agrandie")
        XCTAssertGreaterThan(largeHeight, normalHeight + 40, "La carte grandit avec la police du système")
        // Le bouton d'action et « Passer » restent atteignables, rien n'est coupé.
        journey.scrollTo(journey.ctaButton(.webinar))
        XCTAssertTrue(journey.ctaButton(.webinar).isHittable)
        XCTAssertTrue(journey.skipButton(.webinar).exists)
        XCTAssertGreaterThanOrEqual(journey.ctaButton(.webinar).frame.height, 44)
        screenshot("Police agrandie : bouton atteignable")
    }
}
