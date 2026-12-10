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
}
