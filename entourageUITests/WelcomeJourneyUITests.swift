import XCTest

/// Scénarios end-to-end du parcours de bienvenue (EN-9653).
///
/// Chaque scénario part d'un `home/summary` en fake data, clique comme un utilisateur, vérifie
/// ce qui est affiché ET ce qui est réellement envoyé au backend (faux), et laisse une capture par étape
/// dans `test-screenshots/<scénario>/`.
final class WelcomeJourneyUITests: UITestCase {

    private var journey: WelcomeJourneyScreen { WelcomeJourneyScreen(app: app) }

    private let skipRoute = "POST users/onboarding_step_skipped"

    // Contrat backend, écrit en dur : `step` attendu pour chaque étape.
    private let skipApiStep: [WelcomeJourneyScreen.Step: String] = [
        .video: "welcome_watched",
        .national: "neighborhood_national",
        .webinar: "webinar_or_first_steps",
        .papotages: "papotages"
    ]

    // Contrat : l'ouverture d'une étape doit appeler ce endpoint.
    private let routeOpenedByStep: [WelcomeJourneyScreen.Step: String] = [
        .video: "GET resources/welcome",
        .national: "GET neighborhoods/national",
        .webinar: "GET outings/firsts_steps",
        .papotages: "GET outings"
    ]

    // MARK: - Affichage

    func testFirstDisplayEverythingIsAccessible() {
        launchApp(events: [])
        XCTAssertTrue(journey.waitUntilVisible(), "Le parcours de bienvenue doit s'afficher")
        screenshot("Accueil – parcours au premier affichage")
        auditAccessibility("Parcours de bienvenue")

        for step in WelcomeJourneyScreen.Step.allCases {
            XCTAssertEqual(journey.state(of: step), .todo, "\(step) doit être à faire")
            journey.scrollTo(journey.ctaButton(step))
            XCTAssertTrue(journey.ctaButton(step).isHittable, "\(step) : bouton principal inaccessible (étape verrouillée ?)")
            XCTAssertTrue(journey.skipButton(step).exists, "\(step) : « Passer » manquant")
        }
        screenshot("Dernière étape accessible sans avoir fait les précédentes")
    }

    func testResumeFromSummaryShowsDoneSkippedAndTodo() {
        launchApp(events: [
            "onboarding.resource.welcome_watched",
            "onboarding.neighborhood.national_skipped"
        ])
        XCTAssertTrue(journey.waitUntilVisible())

        XCTAssertEqual(journey.state(of: .video), .done)
        XCTAssertEqual(journey.state(of: .national), .skipped)
        XCTAssertEqual(journey.state(of: .webinar), .todo)
        XCTAssertEqual(journey.state(of: .papotages), .todo)
        XCTAssertEqual(journey.progress.label, "1 étape faite sur 4", "Seule l'étape réellement faite compte dans la progression")
        XCTAssertTrue(journey.redoButton(.national).exists, "« Découvrir cette étape » attendu sur l'étape passée")
        XCTAssertFalse(journey.skipButton(.video).exists, "Pas de « Passer » sur une étape terminée")
        screenshot("Une étape faite, une passée")
    }

    // MARK: - EN-9938 : compteur visible et numéro d'étape

    /// Compteur visible à droite des capsules, pluralisé (singulier pour 0 et 1, pluriel dès 2), qui compte les étapes faites.
    func testEN9938_progressCounterIsVisibleAndPluralized() {
        let expected: [([String], String)] = [
            ([], "0 étape faite sur 4"),
            (["onboarding.resource.welcome_watched"], "1 étape faite sur 4"),
            (["onboarding.resource.welcome_watched", "onboarding.neighborhood.national"], "2 étapes faites sur 4")
        ]
        for (events, label) in expected {
            launchApp(events: events)
            XCTAssertTrue(journey.waitUntilVisible())
            XCTAssertEqual(journey.progress.label, label)
            XCTAssertTrue(journey.progress.isHittable || journey.progress.exists, "Compteur visible")
            let frame = journey.progress.frame
            XCTAssertGreaterThan(frame.maxX, app.frame.width * 0.6, "Compteur à droite des capsules")
            XCTAssertLessThan(frame.maxX, app.frame.width + 1, "Compteur dans l'écran")
            XCTAssertFalse(app.staticTexts["étape(s)"].exists, "Jamais « étape(s) »")
            screenshot("Compteur : \(label)")
            app.terminate()
        }
    }

    /// « Étape 1 » à « Étape 4 » au-dessus du titre des 4 cartes, y compris terminée et passée ; « Passer » sur la ligne du bouton.
    func testEN9938_everyCardShowsItsStepNumberAndTheCardLayoutFollowsTheMockup() {
        launchApp(events: ["onboarding.resource.welcome_watched", "onboarding.neighborhood.national_skipped"])
        XCTAssertTrue(journey.waitUntilVisible())

        XCTAssertEqual(journey.state(of: .video), .done)
        XCTAssertEqual(journey.state(of: .national), .skipped)
        for (index, step) in WelcomeJourneyScreen.Step.allCases.enumerated() {
            XCTAssertEqual(journey.stepNumber(step).label, "Étape \(index + 1)", "Numéro de la carte \(step)")
            XCTAssertLessThan(journey.stepNumber(step).frame.minY, journey.card(step).frame.minY + 40, "Numéro en haut de la carte")
        }
        // Terminée : coche + « Terminé » + aucun bouton.
        XCTAssertTrue(journey.card(.video).staticTexts["Terminé"].exists, "Pastille « Terminé »")
        XCTAssertFalse(journey.ctaButton(.video).exists)
        XCTAssertFalse(journey.skipButton(.video).exists)
        // Carte compacte (environ 150 pt, jusqu'à 190 pt avec un titre sur 2 lignes et le numéro d'étape).
        let height = journey.card(.webinar).frame.height
        XCTAssertLessThanOrEqual(height, 190)
        XCTAssertGreaterThanOrEqual(height, 120)
        // « Passer » sur la même ligne que le bouton d'action, à sa droite (étape à faire visible : il faut peut-être défiler).
        journey.scrollTo(journey.ctaButton(.webinar))
        let cta = journey.ctaButton(.webinar).frame, skip = journey.skipButton(.webinar).frame
        XCTAssertLessThan(abs(cta.midY - skip.midY), 6, "« Passer » sur la même ligne que le bouton")
        XCTAssertGreaterThan(skip.minX, cta.maxX - 1, "« Passer » à droite du bouton")
        screenshot("Numéros d'étape sur les 4 cartes")
    }

    // MARK: - « Passer » : une étape = un scénario

    func testSkipVideoStep() { assertSkipping(.video) }
    func testSkipNationalGroupsStep() { assertSkipping(.national) }
    func testSkipWebinarStep() { assertSkipping(.webinar) }
    func testSkipPapotagesStep() { assertSkipping(.papotages) }

    private func assertSkipping(_ step: WelcomeJourneyScreen.Step, file: StaticString = #filePath, line: UInt = #line) {
        launchApp(events: [])
        XCTAssertTrue(journey.waitUntilVisible(), file: file, line: line)
        screenshot("Avant de passer \(step.rawValue)")

        self.step("Tap sur Passer (\(step.rawValue))") {
            journey.skip(step)
            XCTAssertTrue(journey.waitForState(.skipped, of: step), "\(step) doit passer en « Passée »", file: file, line: line)
        }

        // Ce qui est parti au backend
        let sent = requests(matching: skipRoute)
        XCTAssertEqual(sent.count, 1, "Un seul appel de skip attendu", file: file, line: line)
        XCTAssertEqual(sent.first?.body["step"] as? String, skipApiStep[step], file: file, line: line)

        // Ce qui est affiché
        XCTAssertTrue(journey.redoButton(step).exists, file: file, line: line)
        XCTAssertFalse(journey.skipButton(step).exists, "Plus de « Passer » une fois l'étape passée", file: file, line: line)
        XCTAssertEqual(journey.progress.label, "0 étape faite sur 4", "Passer une étape ne la compte pas comme terminée", file: file, line: line)
        for other in WelcomeJourneyScreen.Step.allCases where other != step {
            XCTAssertEqual(journey.state(of: other), .todo, "\(other) ne doit pas être impactée", file: file, line: line)
        }
    }

    /// Régression : le « Passer » doit s'afficher immédiatement, même si le serveur met 5 s à répondre.
    func testSkipIsInstantEvenWhenTheServerIsSlow() {
        launchApp(events: [], skipDelayMs: 5_000)
        XCTAssertTrue(journey.waitUntilVisible())

        let tapDate = Date()
        step("Passer l'étape vidéo avec un serveur lent") {
            journey.skip(.video)
            XCTAssertTrue(journey.waitForState(.skipped, of: .video, timeout: 1.5),
                          "L'étape doit passer en « Passée » sans attendre la réponse du serveur")
        }
        XCTAssertLessThan(Date().timeIntervalSince(tapDate), 4, "Le basculement ne doit pas dépendre du serveur")

        // La requête est bien partie, et l'état reste « Passée » quand le serveur finit par répondre.
        XCTAssertEqual(requests(matching: skipRoute).first?.body["step"] as? String, "welcome_watched")
        RunLoop.current.run(until: Date().addingTimeInterval(6))
        XCTAssertEqual(journey.state(of: .video), .skipped)
        XCTAssertEqual(requests(matching: skipRoute).count, 1)
    }

    func testSkippingEveryStepEndsTheJourney() {
        launchApp(events: [], environment: ["UITEST_CELEBRATION_SEEN": "0"])
        XCTAssertTrue(journey.waitUntilVisible())

        for step in WelcomeJourneyScreen.Step.allCases {
            self.step("Passer \(step.rawValue)") {
                journey.skip(step)
                if step != .papotages {
                    XCTAssertTrue(journey.waitForState(.skipped, of: step))
                }
            }
        }

        // Tout a été passé : plus d'étapes, pas d'encart vert, la fenêtre de félicitations prend le relais.
        XCTAssertTrue(congratsTitle.waitForExistence(timeout: 10), "Tout passé : la fenêtre de félicitations s'affiche")
        XCTAssertEqual(requests(matching: skipRoute).compactMap { $0.body["step"] as? String },
                       ["welcome_watched", "neighborhood_national", "webinar_or_first_steps", "papotages"])
        screenshot("Parcours terminé")
    }

    // MARK: - Masquer le parcours (menu ⋯)

    func testHidingTheJourneyRemovesItAndSkipsRemainingSteps() {
        launchApp(events: ["onboarding.resource.welcome_watched"])
        XCTAssertTrue(journey.waitUntilVisible())

        step("Ouvrir le menu ⋯ puis « Masquer le parcours »") {
            journey.scrollTo(journey.moreButton)
            journey.moreButton.tap()
            app.buttons["Masquer le parcours"].tap()
        }
        step("Confirmer dans la bottom sheet") {
            let confirm = app.buttons["welcome_journey_hide_confirm"]
            XCTAssertTrue(confirm.waitForExistence(timeout: 5))
            screenshot("Bottom sheet de confirmation")
            confirm.tap()
        }

        let gone = NSPredicate(format: "exists == false")
        wait(for: [expectation(for: gone, evaluatedWith: journey.card(.national))], timeout: 10)
        XCTAssertFalse(congratsTitle.exists, "Parcours masqué par l'utilisateur : pas de félicitations")
        // Les étapes restantes sont passées côté backend (la vidéo, déjà faite, ne l'est pas).
        XCTAssertEqual(requests(matching: skipRoute).compactMap { $0.body["step"] as? String }.sorted(),
                       ["neighborhood_national", "papotages", "webinar_or_first_steps"])
        screenshot("Parcours masqué")
    }

    // MARK: - Clics et vues : chaque étape ouvre le bon écran / appelle le bon endpoint

    func testTapVideoStepOpensWelcomeVideo() { assertOpening(.video) }
    func testTapNationalGroupsStepOpensGroupsList() { assertOpening(.national) }
    func testTapWebinarStepOpensFirstStepsEvents() { assertOpening(.webinar) }
    func testTapPapotagesStepOpensPapotagesEvents() { assertOpening(.papotages) }

    private func assertOpening(_ step: WelcomeJourneyScreen.Step, file: StaticString = #filePath, line: UInt = #line) {
        launchApp(events: [])
        XCTAssertTrue(journey.waitUntilVisible(), file: file, line: line)

        self.step("Tap sur le bouton principal (\(step.rawValue))", settle: 1.5) {
            journey.tapCTA(step)
            let route = routeOpenedByStep[step]!
            XCTAssertNotNil(waitForRequest(route), file: file, line: line)
        }

        // Ouvrir une étape ne la saute ni ne la termine.
        XCTAssertTrue(requests(matching: skipRoute).isEmpty, "Ouvrir une étape ne doit pas la passer", file: file, line: line)
        // Et un seul endpoint d'étape est appelé : pas de fuite vers une autre étape.
        // (« GET outings » de l'onglet événements est un préfixe des routes webinaire : on ne le contrôle pas ici.)
        let otherRoutes = routeOpenedByStep.filter { $0.key != step && $0.key != .papotages }.map(\.value)
        for route in otherRoutes {
            XCTAssertTrue(requests(matching: route).isEmpty, "\(route) ne devrait pas être appelé en ouvrant \(step)", file: file, line: line)
        }
    }

    func testWatchingTheVideoMarksTheStepDone() {
        launchApp(events: [])
        XCTAssertTrue(journey.waitUntilVisible())

        step("Ouvrir la vidéo", settle: 1.5) { journey.tapCTA(.video) }
        waitForRequest("GET resources/welcome")

        let continueButton = app.buttons["Continuer"]
        XCTAssertTrue(continueButton.waitForExistence(timeout: 10), "Bouton « Continuer » de la vidéo")
        step("Continuer après la vidéo", settle: 1.0) {
            // Le bouton peut être grisé quelques secondes tant que la vidéo n'est pas « vue ».
            let enabled = NSPredicate(format: "isEnabled == true")
            wait(for: [expectation(for: enabled, evaluatedWith: continueButton)], timeout: 15)
            continueButton.tap()
        }

        XCTAssertNotNil(waitForRequest("POST resources/4242/users"))
        XCTAssertTrue(journey.waitUntilVisible())
        XCTAssertTrue(journey.waitForState(.done, of: .video, timeout: 15))
        XCTAssertEqual(journey.progress.label, "1 étape faite sur 4")
        XCTAssertTrue(requests(matching: skipRoute).isEmpty)
        screenshot("Vidéo terminée")
    }

    func testRediscoverASkippedStepOpensItWithoutChangingItsState() {
        launchApp(events: ["onboarding.outing.papotages_skipped"])
        XCTAssertTrue(journey.waitUntilVisible())
        journey.scrollTo(journey.redoButton(.papotages))

        step("Découvrir cette étape (papotages)", settle: 1.5) { journey.redoButton(.papotages).tap() }
        XCTAssertNotNil(waitForRequest("GET outings"))
        XCTAssertTrue(requests(matching: skipRoute).isEmpty)
    }

    // MARK: - Tableau debug (long click sur le logo)

    func testDebugPanelListsTheWholeJourneyAndFollowsEachClick() {
        launchApp(events: ["onboarding.resource.welcome_watched"])
        XCTAssertTrue(journey.waitUntilVisible())

        step("Long click sur le logo") { journey.toggleDebugPanel() }
        XCTAssertTrue(journey.debugRow(.video).waitForExistence(timeout: 5), "Le tableau debug doit s'afficher")
        for debugStep in WelcomeJourneyScreen.Step.allCases {
            XCTAssertTrue(journey.debugRow(debugStep).exists, "\(debugStep) absent du tableau debug")
        }
        XCTAssertTrue((journey.debugRow(.video).value as? String ?? "").contains("terminée"))
        XCTAssertTrue((journey.debugRow(.webinar).value as? String ?? "").contains("à faire"))

        // L'étape « groupes » reste visible au-dessus du tableau (qui recouvre le bas de l'écran).
        step("Passer l'étape groupes") {
            journey.skip(.national)
            XCTAssertTrue(journey.waitForState(.skipped, of: .national))
        }

        let row = journey.debugRow(.national)
        let updated = NSPredicate(format: "value CONTAINS 'passée'")
        wait(for: [expectation(for: updated, evaluatedWith: row)], timeout: 10)
    }

    // MARK: - EN-9945 : fenêtre de félicitations

    private let allStepsDone = [
        "onboarding.resource.welcome_watched",
        "onboarding.neighborhood.national",
        "onboarding.outing.webinar_or_first_steps",
        "onboarding.outing.papotages"
    ]

    private var congratsTitle: XCUIElement { app.staticTexts["welcome_celebration_title"] }
    private var congratsButton: XCUIElement { app.buttons["welcome_celebration_cta"] }

    func testEN9945_N1_congratulationsAppearsWhenEveryStepIsDoneAndClosesOnTheButton() {
        launchApp(events: allStepsDone, environment: ["UITEST_CELEBRATION_SEEN": "0"])
        XCTAssertTrue(congratsTitle.waitForExistence(timeout: 20), "La fenêtre de félicitations doit s'afficher")
        XCTAssertTrue(congratsButton.exists)
        screenshot("Fenêtre de félicitations")
        auditAccessibility("Fenêtre de félicitations")
        step("Tap sur C'est parti") { congratsButton.tap() }
        XCTAssertTrue(waitForDisappearance(of: congratsTitle), "La fenêtre doit se fermer")
        screenshot("Retour sur l'accueil")
    }

    // Casse 1 : un parcours entamé mais pas terminé ne déclenche rien.
    func testEN9945_F01_noCongratulationsWhileAStepIsStillTodo() {
        launchApp(events: ["onboarding.resource.welcome_watched", "onboarding.neighborhood.national", "onboarding.outing.papotages"], environment: ["UITEST_CELEBRATION_SEEN": "0"])
        XCTAssertTrue(journey.waitUntilVisible())
        XCTAssertFalse(congratsTitle.waitForExistence(timeout: 3), "Une étape reste à faire : pas de félicitations")
        screenshot("Trois étapes sur quatre")
    }

    // Casse 2 : une fois fermée, la fenêtre ne revient pas en changeant d'onglet et en revenant.
    func testEN9945_F02_congratulationsDoesNotComeBackAfterBeingClosed() {
        launchApp(events: allStepsDone, environment: ["UITEST_CELEBRATION_SEEN": "0"])
        XCTAssertTrue(congratsTitle.waitForExistence(timeout: 20))
        congratsButton.tap()
        XCTAssertTrue(waitForDisappearance(of: congratsTitle))
        app.tabBars.buttons.element(boundBy: 1).tap()
        app.tabBars.buttons.element(boundBy: 0).tap()
        XCTAssertFalse(congratsTitle.waitForExistence(timeout: 3), "La fenêtre ne doit s'afficher qu'une fois")
        screenshot("Retour sur l'accueil sans fenêtre")
    }

    // Casse 3 : passer toutes les étapes compte comme un parcours terminé.
    func testEN9945_F03_skippingEveryStepAlsoCongratulates() {
        launchApp(events: [
            "onboarding.resource.welcome_watched_skipped", "onboarding.neighborhood.national_skipped",
            "onboarding.outing.webinar_or_first_steps_skipped", "onboarding.outing.papotages_skipped"
        ], environment: ["UITEST_CELEBRATION_SEEN": "0"])
        XCTAssertTrue(congratsTitle.waitForExistence(timeout: 20), "Tout passé = parcours terminé")
        screenshot("Félicitations après tout passé")
    }

    private var congratsClose: XCUIElement { app.buttons["welcome_celebration_close"] }
    private var confettiMarker: XCUIElement { app.otherElements["welcome_celebration_confetti"] }

    // Casse 4 : la croix ferme la fenêtre et laisse sur l'accueil ; la photo et la croix sont présentes.
    func testEN9945_F04_closeCrossDismissesTheWindow() {
        launchApp(events: allStepsDone, environment: ["UITEST_CELEBRATION_SEEN": "0"])
        XCTAssertTrue(congratsTitle.waitForExistence(timeout: 20))
        XCTAssertTrue(app.images["welcome_celebration_photo"].exists, "Photo en haut de la carte")
        XCTAssertTrue(congratsClose.exists, "Croix de fermeture")
        XCTAssertEqual(confettiMarker.value as? String, "confetti")
        step("Tap sur la croix") { congratsClose.tap() }
        XCTAssertTrue(waitForDisappearance(of: congratsTitle))
        XCTAssertTrue(app.tabBars.buttons.element(boundBy: 0).exists, "On reste sur l'accueil")
        XCTAssertFalse(journey.card(.video).exists, "Le parcours terminé ne s'affiche plus, sans encart")
        screenshot("Accueil après la croix")
    }

    // Casse 5 : « Réduire les animations » : la fenêtre s'affiche sans confettis.
    func testEN9945_F05_reduceMotionShowsNoConfetti() {
        launchApp(events: allStepsDone, environment: ["UITEST_CELEBRATION_SEEN": "0"], extraArguments: ["-UITestReduceMotion"])
        XCTAssertTrue(congratsTitle.waitForExistence(timeout: 20))
        XCTAssertEqual(confettiMarker.value as? String, "still", "Aucune animation avec « Réduire les animations »")
        screenshot("Félicitations sans animation")
    }

    // Casse 6 : une fois vue, la fenêtre ne revient pas à la relance de l'app (clé par utilisateur conservée).
    func testEN9945_F06_notShownAgainAfterRelaunch() {
        launchApp(events: allStepsDone, environment: ["UITEST_CELEBRATION_SEEN": "0"])
        XCTAssertTrue(congratsTitle.waitForExistence(timeout: 20))
        // L'app est quittée pendant l'affichage, sans fermer la fenêtre.
        app.terminate()
        launchApp(events: allStepsDone, environment: ["UITEST_CELEBRATION_SEEN": "0"], extraArguments: ["-UITestKeepCelebrationFlag"])
        XCTAssertTrue(app.tabBars.buttons.element(boundBy: 0).waitForExistence(timeout: 20))
        XCTAssertFalse(congratsTitle.waitForExistence(timeout: 5), "Déjà vue : jamais réaffichée")
        screenshot("Relance sans fenêtre")
    }

    // Casse 7 : un parcours masqué par l'utilisateur n'affiche pas la fenêtre.
    func testEN9945_F07_hiddenJourneyShowsNoCongratulations() {
        launchApp(events: allStepsDone, environment: ["UITEST_JOURNEY_HIDDEN": "1", "UITEST_CELEBRATION_SEEN": "0"])
        XCTAssertTrue(app.tabBars.buttons.element(boundBy: 0).waitForExistence(timeout: 20))
        XCTAssertFalse(congratsTitle.waitForExistence(timeout: 5))
    }

    private func waitForDisappearance(of element: XCUIElement, timeout: TimeInterval = 8) -> Bool {
        let e = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: element)
        return XCTWaiter().wait(for: [e], timeout: timeout) == .completed
    }
}
