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
        XCTAssertGreaterThanOrEqual(button.height, 44, "« Voir tout » : zone tactile d'au moins 44 pt de haut")
        XCTAssertGreaterThanOrEqual(button.width, 44, "« Voir tout » : zone tactile d'au moins 44 pt de large")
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
        // P09 : une carte terminée ou passée (sans bouton) a la hauteur de son contenu, plus basse que celle d'une étape à faire.
        XCTAssertLessThan(journey.card(.video).frame.height, normalHeight - 20, "Carte « Terminé » au contenu")
        XCTAssertLessThan(journey.card(.national).frame.height, normalHeight, "Carte « Passée » au contenu")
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

    // MARK: - EN-9939 : « Événements à venir »

    private var upcomingTitle: XCUIElement { text("Événements à venir") }
    private var upcomingSeeAll: XCUIElement { app.buttons["home_my_events_see_all"] }
    private func eventCard(_ id: Int) -> XCUIElement { app.buttons["home_my_event_\(id)"] }
    /// Cartes d'événement présentes sur l'accueil, de gauche à droite.
    private var eventCardIds: [Int] {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'home_my_event_'")).allElementsBoundByIndex
            .sorted { $0.frame.minX < $1.frame.minX }
            .compactMap { Int($0.identifier.replacingOccurrences(of: "home_my_event_", with: "")) }
    }

    /// Un événement au format de `GET outings`. Dates en 2099 (futures) ou 2020 (terminées) : le test ne dépend pas de la date du jour.
    private func outing(_ id: Int, _ title: String, start: String, end: String? = nil, status: String = "open",
                        online: Bool = false, member: Bool = false) -> [String: Any] {
        var metadata: [String: Any] = ["starts_at": start + "T17:00:00.000+00:00", "display_address": "Rue de Test, Paris 11e"]
        if let end = end { metadata["ends_at"] = end + "T19:00:00.000+00:00" }
        return ["id": id, "uuid": "uitest-outing-\(id)", "uuid_v2": "uitest-outing-\(id)", "status": status, "title": title,
                "online": online, "member": member, "members_count": 3, "metadata": metadata]
    }

    private func json(_ list: [[String: Any]]) -> String {
        String(data: (try? JSONSerialization.data(withJSONObject: list)) ?? Data("[]".utf8), encoding: .utf8) ?? "[]"
    }

    private func homeEnvironment(registered: [[String: Any]], nearby: [[String: Any]], extra: [String: String] = [:]) -> [String: String] {
        ["UITEST_REGISTERED_EVENTS": json(registered), "UITEST_NEARBY_EVENTS": json(nearby)].merging(extra) { $1 }
    }

    /// Inscrit d'abord (badge), puis les proches par date ; un événement dans les deux listes n'apparaît qu'une fois ; date courte ;
    /// « Voir tout » ouvre l'onglet Événements ; appuyer sur une carte ouvre l'événement. Sans « Mes événements ».
    func testUpcomingEventsShowRegisteredFirstThenNearbyByDate() {
        // Samedi 14 mars 2099 (inscrit), jeudi 12 (proche), dimanche 15 (proche) ; l'événement 701 est dans les deux listes.
        let saturday = outing(701, "Atelier couture", start: "2099-03-14", member: true)
        launchApp(events: welcomeDone, environment: homeEnvironment(
            registered: [saturday],
            nearby: [outing(802, "Dimanche en famille", start: "2099-03-15"), saturday, outing(801, "Café du jeudi", start: "2099-03-12")]))
        waitForHome()

        XCTAssertTrue(upcomingTitle.waitForExistence(timeout: 10), "Titre « Événements à venir »")
        XCTAssertTrue(eventCard(701).waitForExistence(timeout: 10))
        XCTAssertFalse(text("Mes événements").exists, "« Mes événements » n'existe plus")
        XCTAssertEqual(eventCardIds, [701, 801, 802], "Inscrit d'abord, puis les proches par date, sans doublon")
        screenshot("Événements à venir : inscrit puis proches")

        // Badge pour l'inscrit seulement : le libellé d'accessibilité commence par « Inscrit ».
        XCTAssertTrue(eventCard(701).label.hasPrefix("Inscrit. Atelier couture."), eventCard(701).label)
        XCTAssertFalse(eventCard(801).label.contains("Inscrit"), eventCard(801).label)
        // Date courte : « Sam. 14 mars à 18 h » (l'heure dépend du fuseau du simulateur).
        XCTAssertNotNil(eventCard(801).label.range(of: "Jeu\\. 12 mars à \\d{1,2} h", options: .regularExpression), "Date courte : \(eventCard(801).label)")
        XCTAssertTrue(eventCard(801).label.contains("Paris 11e"), "Lieu")

        // « Voir tout » à droite du titre.
        XCTAssertTrue(upcomingSeeAll.exists && upcomingSeeAll.isHittable, "« Voir tout »")
        XCTAssertEqual(upcomingSeeAll.label, "Voir tout")
        XCTAssertGreaterThan(upcomingSeeAll.frame.minX, upcomingTitle.frame.maxX, "« Voir tout » à droite du titre")

        step("Appui sur une carte ouvre l'événement") {
            eventCard(701).tap()
            XCTAssertNotNil(waitForRequest("GET outings/701"), "Le détail de l'événement est demandé")
        }
        screenshot("Détail de l'événement", settle: 1)
    }

    func testUpcomingEventsSeeAllOpensTheEventsTab() {
        launchApp(events: welcomeDone, environment: homeEnvironment(registered: [], nearby: [outing(801, "Café du jeudi", start: "2099-03-12")]))
        waitForHome()
        XCTAssertTrue(eventCard(801).waitForExistence(timeout: 10), "Un événement proche sans inscription s'affiche")
        XCTAssertFalse(eventCard(801).label.contains("Inscrit"))
        XCTAssertTrue(upcomingSeeAll.isHittable)
        upcomingSeeAll.tap()
        XCTAssertTrue(app.tabBars.buttons["Événements"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.tabBars.buttons["Événements"].isSelected, "L'onglet Événements est ouvert")
        screenshot("Onglet Événements ouvert par Voir tout", settle: 1)
    }

    /// Échec (b) : aucun événement dans les deux listes : titre conservé, carte « Rencontrez vos voisins », bouton « Proposer un
    /// événement » (plus de « Voir les événements »), lien vers le guide, pas de « Voir tout » ; les deux liens fonctionnent.
    func testUpcomingEventsEmptyStateProposesAnEventAndLinksToTheGuide() {
        launchApp(events: welcomeDone, environment: homeEnvironment(registered: [], nearby: [], extra: ["UITEST_GUIDE": "1"]))
        waitForHome()

        XCTAssertTrue(upcomingTitle.waitForExistence(timeout: 10), "Le titre reste affiché à l'état vide")
        XCTAssertTrue(text("Rencontrez vos voisins").waitForExistence(timeout: 5))
        let subtitle = anyElement("home_events_empty_subtitle")
        // VoiceOver lit la phrase d'un trait (le retour à la ligne devient une espace) ; à l'écran, deux lignes au moins.
        XCTAssertEqual(subtitle.label, "Il n'y a pas d'événements pour le moment. Vous pouvez en proposer un et inviter vos voisins.")
        XCTAssertGreaterThan(subtitle.frame.height, 30, "Deux phrases sur deux lignes")
        let propose = app.buttons["home_events_propose"]
        XCTAssertEqual(propose.label, "Proposer un événement")
        XCTAssertEqual(app.buttons["home_events_read_guide"].label, "Lire le guide pour organiser un événement")
        XCTAssertFalse(app.buttons["Voir les événements"].exists, "« Voir les événements » n'existe plus")
        XCTAssertFalse(upcomingSeeAll.exists && upcomingSeeAll.isHittable, "« Voir tout » est masqué")
        XCTAssertTrue(eventCardIds.isEmpty)
        screenshot("État vide")

        step("Lire le guide ouvre la fiche pédagogique") {
            let guide = app.buttons["home_events_read_guide"]
            scrollToVisible(guide)
            guide.tap()
        }
        screenshot("Fiche du guide", settle: 1)
        XCTAssertTrue(text("Contenu pédagogique").waitForExistence(timeout: 10), "La fiche pédagogique s'ouvre")
        app.buttons["Retour"].tap()

        step("Proposer un événement ouvre la création") {
            let button = app.buttons["home_events_propose"]
            scrollToVisible(button)
            button.tap()
            XCTAssertTrue(anyElement("event_form_title").waitForExistence(timeout: 10), "Le formulaire de création d'événement s'ouvre")
        }
        screenshot("Création d'un événement", settle: 1)
    }

    /// Échec (c) : annulés et terminés écartés, doublon (liste inscrits et liste proches) une seule fois, 5 cartes au plus, inscrits en tête.
    func testUpcomingEventsDropCancelledAndFinishedEventsAndKeepFive() {
        let mine = outing(701, "Mon atelier", start: "2099-03-20", member: true)
        let registered = [mine,
                          outing(702, "Mon événement annulé", start: "2099-03-10", status: "cancelled", member: true),
                          outing(703, "Mon événement terminé", start: "2020-03-10", end: "2020-03-10", member: true)]
        let nearby = [mine,
                      outing(811, "Proche 1", start: "2099-03-11"), outing(812, "Proche 2", start: "2099-03-12"),
                      outing(813, "Proche 3", start: "2099-03-13"), outing(814, "Proche 4", start: "2099-03-14"),
                      outing(815, "Proche 5", start: "2099-03-15"), outing(816, "Proche 6", start: "2099-03-16"),
                      outing(817, "Proche annulé", start: "2099-03-09", status: "cancelled")]
        launchApp(events: welcomeDone, environment: homeEnvironment(registered: registered, nearby: nearby))
        waitForHome()

        XCTAssertTrue(eventCard(701).waitForExistence(timeout: 10))
        XCTAssertEqual(eventCardIds, [701, 811, 812, 813, 814],
                       "5 cartes : l'inscrit (une seule fois) puis les 4 plus proches dans le temps ; ni annulés ni terminés")
        screenshot("Cinq événements au plus")
    }

    /// Échec (e) : l'appel des événements proches échoue (erreur serveur) : les inscriptions restent affichées. Sans inscription,
    /// on ne sait pas s'il n'y a rien : ni état vide ni titre orphelin.
    func testUpcomingEventsStillShowRegisteredEventsWhenTheNearbyCallFails() {
        launchApp(events: welcomeDone, environment: homeEnvironment(
            registered: [outing(701, "Mon atelier", start: "2099-03-20", member: true)], nearby: [],
            extra: ["UITEST_NEARBY_FAILS": "1"]))
        waitForHome()
        XCTAssertTrue(eventCard(701).waitForExistence(timeout: 10), "L'inscription reste affichée")
        XCTAssertEqual(eventCardIds, [701])
        XCTAssertTrue(upcomingTitle.exists)
        XCTAssertTrue(eventCard(701).label.hasPrefix("Inscrit."))
        XCTAssertFalse(text("Rencontrez vos voisins").exists, "Pas d'état vide")
        XCTAssertFalse(requests(matching: "GET outings").isEmpty, "L'appel des proches a bien eu lieu (et échoué)")
        screenshot("Proches en erreur, inscrit affiché")
        app.terminate()

        launchApp(events: welcomeDone, environment: homeEnvironment(registered: [], nearby: [], extra: ["UITEST_NEARBY_FAILS": "1"]))
        waitForHome()
        XCTAssertNotNil(waitForRequest("GET outings"))
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        XCTAssertFalse(upcomingTitle.exists, "Pas de titre orphelin")
        XCTAssertFalse(text("Rencontrez vos voisins").exists, "Pas d'état vide quand on ne sait pas")
        screenshot("Proches en erreur et aucune inscription : rien")
    }

    /// Sans suggestion, la section monte juste sous le carrousel du parcours, avant les outils solidaires.
    func testUpcomingEventsComeRightAfterTheJourneyCarouselWhenThereIsNoSuggestion() {
        launchApp(events: [], environment: homeEnvironment(registered: [], nearby: [outing(801, "Café du jeudi", start: "2099-03-12")]))
        let journey = WelcomeJourneyScreen(app: app)
        XCTAssertTrue(journey.waitUntilVisible())
        XCTAssertTrue(upcomingTitle.waitForExistence(timeout: 10))
        let carousel = journey.carousel.frame
        XCTAssertGreaterThan(upcomingTitle.frame.minY, carousel.maxY - 1, "Sous le carrousel")
        XCTAssertLessThan(upcomingTitle.frame.minY - carousel.maxY, 90, "Juste sous le carrousel, sans zone vide")
        screenshot("Événements à venir juste après le carrousel")
    }

    /// Avec une suggestion, la section reste sous ses zones. Sans parcours ni suggestion, elle est en tête de l'accueil.
    func testUpcomingEventsStayBelowTheSuggestionAndMoveUpWithoutIt() {
        let nearby = [outing(801, "Café du jeudi", start: "2099-03-12")]
        launchApp(events: welcomeDone, suggestions: "full", environment: homeEnvironment(registered: [], nearby: nearby))
        waitForHome()
        XCTAssertTrue(text("Une idée de rencontre pour vous").waitForExistence(timeout: 20))
        XCTAssertTrue(eventCard(801).waitForExistence(timeout: 10) || scrollToVisible(eventCard(801)))
        let suggestion = text("Une idée de rencontre pour vous").frame.minY
        XCTAssertFalse(upcomingTitle.exists && upcomingTitle.frame.minY < suggestion, "Sous la suggestion, pas au-dessus")
        scrollToVisible(upcomingTitle)
        screenshot("Avec suggestion : événements dessous")
        app.terminate()

        launchApp(events: welcomeDone, environment: homeEnvironment(registered: [], nearby: nearby))
        waitForHome()
        XCTAssertTrue(upcomingTitle.waitForExistence(timeout: 10))
        XCTAssertLessThan(upcomingTitle.frame.minY, 520, "Sans suggestion ni parcours, la section est en tête de l'accueil")
        XCTAssertLessThan(upcomingTitle.frame.minY, text("Vos outils solidaires").frame.minY)
        screenshot("Sans suggestion : événements en tête")
    }
}
