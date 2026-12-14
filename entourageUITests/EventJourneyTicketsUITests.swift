import XCTest

/// Scénarios de bout en bout des trois tickets du parcours participant (epic EN-9902), avec pour chacun les cas
/// nominaux (`N…`) et 10 cas où « ça ne marche pas » (`F1…F10`). Les identifiants sont les mêmes que côté Android
/// (`app/src/androidTest/.../e2e/Event*ScenarioTest.kt`) pour que le rapport relie les deux plateformes.
///
/// Faux backend (`StubBackend`) : l'événement 701 est ouvert depuis la zone « Autres » de l'accueil ; ses variantes
/// (`UITEST_EVENT_VARIANT`), les pannes (`UITEST_EVENT_JOIN_FAILS`, `UITEST_EVENT_CHAT_FAILS`,
/// `UITEST_CONVERSATION_FAILS`) et le lien universel à ouvrir (`UITEST_OPEN_URL`) se posent au lancement.
class EventJourneyUITestCase: UITestCase {

    private let welcomeDone = [
        "onboarding.resource.welcome_watched_skipped", "onboarding.neighborhood.national_skipped",
        "onboarding.outing.webinar_or_first_steps_skipped", "onboarding.outing.papotages_skipped"
    ]

    static let sheetIds = ["welcome", "how-it-works", "safe-space", "going-alone", "faq"]
    static let sheetReadMinutes = ["welcome": 2, "how-it-works": 1, "safe-space": 2, "going-alone": 2, "faq": 3]

    func element(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }

    func scrollTo(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        var tries = 0
        while !(element.exists && element.isHittable) && tries < 10 {
            app.swipeUp()
            tries += 1
        }
        XCTAssertTrue(element.exists && element.isHittable, "Élément hors écran : \(element)", file: file, line: line)
    }

    /// Lance l'app sur l'accueil (sans ouvrir d'événement) et attend la barre d'onglets.
    func launchHome(environment: [String: String] = [:], language: String = "fr", locale: String = "fr_FR",
                    extraArguments: [String] = [], expectTabBar: Bool = true) {
        launchApp(events: welcomeDone, suggestions: "full", environment: environment,
                  language: language, locale: locale, extraArguments: extraArguments)
        if expectTabBar {
            XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 25), "La barre d'onglets doit s'afficher")
        }
    }

    /// Ouvre la page de l'événement 701 avec le rôle de l'utilisateur et une variante de l'événement.
    func openEvent(role: String, variant: String? = nil, environment: [String: String] = [:], expectPage: Bool = true,
                   language: String = "fr", locale: String = "fr_FR", extraArguments: [String] = []) {
        var env = ["UITEST_EVENT_ROLE": role]
        if let variant = variant { env["UITEST_EVENT_VARIANT"] = variant }
        env.merge(environment) { _, new in new }
        launchHome(environment: env, language: language, locale: locale, extraArguments: extraArguments)
        let row = app.descendants(matching: .any)["suggestion_explorer_others-outing-701"].firstMatch
        var tries = 0
        while !(row.exists && row.isHittable) && tries < 6 {
            app.swipeUp()
            tries += 1
        }
        XCTAssertTrue(row.exists && row.isHittable, "Ligne de l'événement 701 hors écran")
        row.tap()
        if expectPage {
            XCTAssertTrue(app.buttons["event_detail_primary_button"].waitForExistence(timeout: 15), "Le bouton du bas doit s'afficher")
        }
    }

    /// Visiteur d'un événement sans limite de places : « Participer » mène directement à la confirmation.
    func joinUnlimitedEvent(environment: [String: String] = [:]) {
        openEvent(role: "visitor", variant: "unlimited", environment: environment)
        app.buttons["event_detail_primary_button"].tap()
        XCTAssertTrue(element("event_joined_title").waitForExistence(timeout: 12), "Écran de confirmation de l'inscription")
    }

    func clearMessageField() {
        let field = element("event_joined_message")
        scrollTo(field)
        let text = (field.value as? String) ?? ""
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.9)).tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: text.count + 5))
    }

    func labels(containing word: String) -> [String] {
        app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", word)).allElementsBoundByIndex.map(\.label)
    }

    /// Ouvre un lien universel (couture `UITEST_OPEN_URL`) et attend l'accueil.
    /// Une fiche ouverte par le lien recouvre la barre d'onglets : on ne l'attend donc que si `expectTabBar`.
    func launchWithLink(_ path: String, language: String = "fr", locale: String = "fr_FR", extraArguments: [String] = [],
                        expectTabBar: Bool = false) {
        launchHome(environment: ["UITEST_OPEN_URL": "https://preprod.entourage.social" + path],
                   language: language, locale: locale, extraArguments: extraArguments, expectTabBar: expectTabBar)
    }
}

// MARK: - EN-9903 · Écran de confirmation après « Participer »

final class EN9903JoinConfirmationUITests: EventJourneyUITestCase {

    private let welcomeMessage = "Bonjour à tous ! Je m'appelle Camille et j'ai hâte de vous rencontrer !"

    // N — nominaux

    func testEN9903_N1_confirmationScreenIsComplete() {
        joinUnlimitedEvent(environment: ["UITEST_USER_FIRSTNAME": "Camille"])
        XCTAssertTrue(element("event_joined_title").label.hasPrefix("Vous êtes inscrit"), "Titre : \(element("event_joined_title").label)")
        XCTAssertTrue(labels(containing: "C'est noté").isEmpty, "L'ancien titre « C'est noté, à … ! » ne doit plus apparaître")
        XCTAssertFalse(labels(containing: "heureux de vous rencontrer").isEmpty, "Message de valorisation")
        XCTAssertFalse(labels(containing: "Café partagé du 11e").isEmpty, "Rappel : nom de l'événement")
        XCTAssertFalse(labels(containing: "rue des Lilas").isEmpty, "Rappel : adresse")
        XCTAssertTrue(element("event_joined_calendar").exists, "Bouton « Ajouter au calendrier »")
        screenshot("Haut de l'écran", settle: 1)
        scrollTo(element("event_joined_message"))
        XCTAssertEqual(element("event_joined_message").value as? String, welcomeMessage, "Message pré-rempli")
        scrollTo(app.buttons["event_joined_later"])
        XCTAssertTrue(element("event_joined_send").exists)
        screenshot("Bas de l'écran")
    }

    func testEN9903_N2_sendPublishesTheMessageAndOpensTheConversation() {
        joinUnlimitedEvent(environment: ["UITEST_USER_FIRSTNAME": "Camille"])
        scrollTo(app.buttons["event_joined_send"])
        app.buttons["event_joined_send"].tap()
        let sent = waitForRequest("POST outings/701/chat_messages")
        let chat = sent?.body["chat_message"] as? [String: Any]
        XCTAssertEqual(chat?["content"] as? String, welcomeMessage, "Corps publié")
        Thread.sleep(forTimeInterval: 2)
        XCTAssertFalse(element("event_joined_title").exists, "L'écran de confirmation se ferme après l'envoi")
        XCTAssertNotNil(waitForRequest("GET conversations/uitest-outing-701"), "La conversation de l'événement est demandée après l'envoi")
        screenshot("Conversation de l'événement", settle: 1.5)
        XCTAssertTrue(app.staticTexts["Discussion"].waitForExistence(timeout: 8), "L'écran « Discussion » de l'événement est affiché")
    }

    func testEN9903_N3a_titleAgreesWithAFemaleProfile() {
        joinUnlimitedEvent(environment: ["UITEST_USER_GENDER": "female"])
        XCTAssertEqual(element("event_joined_title").label, "Vous êtes inscrite !")
        screenshot("Titre au féminin", settle: 0.5)
    }

    func testEN9903_N3b_titleAgreesWithAMaleProfile() {
        joinUnlimitedEvent(environment: ["UITEST_USER_GENDER": "male"])
        XCTAssertEqual(element("event_joined_title").label, "Vous êtes inscrit !")
        screenshot("Titre au masculin", settle: 0.5)
    }

    func testEN9903_N3c_titleIsNeutralWhenGenderIsUnknown() {
        joinUnlimitedEvent()
        XCTAssertEqual(element("event_joined_title").label, "Vous êtes inscrit(e) !")
        screenshot("Titre neutre", settle: 0.5)
    }

    // F — « ça ne marche pas »

    func testEN9903_F01_joinRejectedByTheServerShowsNoConfirmation() {
        openEvent(role: "visitor", variant: "unlimited", environment: ["UITEST_EVENT_JOIN_FAILS": "1"])
        app.buttons["event_detail_primary_button"].tap()
        waitForRequest("POST outings/701/users")
        XCTAssertFalse(element("event_joined_title").waitForExistence(timeout: 4), "Pas d'écran de confirmation si l'inscription échoue")
        XCTAssertEqual(app.buttons["event_detail_primary_button"].label, "Participer et rejoindre la discussion", "Le bouton « Participer » reste proposé")
        XCTAssertTrue(requests(matching: "POST outings/701/chat_messages").isEmpty)
        screenshot("Inscription refusée", settle: 1)
    }

    func testEN9903_F02_emptyMessageDisablesSend() {
        joinUnlimitedEvent()
        clearMessageField()
        XCTAssertFalse(app.buttons["event_joined_send"].isEnabled, "« Envoyer » inactif champ vide")
        screenshot("Champ vide", settle: 0.5)
    }

    func testEN9903_F03_whitespaceOnlyMessageDisablesSend() {
        joinUnlimitedEvent()
        clearMessageField()
        element("event_joined_message").typeText("     ")
        XCTAssertFalse(app.buttons["event_joined_send"].isEnabled, "« Envoyer » inactif avec des espaces seulement")
        screenshot("Espaces seulement", settle: 0.5)
    }

    func testEN9903_F04_sendFailureKeepsTheTextAndShowsAnError() {
        joinUnlimitedEvent(environment: ["UITEST_EVENT_CHAT_FAILS": "1", "UITEST_USER_FIRSTNAME": "Camille"])
        scrollTo(app.buttons["event_joined_send"])
        app.buttons["event_joined_send"].tap()
        waitForRequest("POST outings/701/chat_messages")
        XCTAssertTrue(element("event_joined_error").waitForExistence(timeout: 8), "Message d'erreur")
        XCTAssertTrue(element("event_joined_title").exists, "On reste sur l'écran de confirmation")
        XCTAssertEqual(element("event_joined_message").value as? String, welcomeMessage, "Le texte saisi est conservé")
        screenshot("Échec d'envoi", settle: 0.5)
    }

    func testEN9903_F05_doubleTapOnSendPublishesOnlyOnce() {
        joinUnlimitedEvent(environment: ["UITEST_USER_FIRSTNAME": "Camille"])
        scrollTo(app.buttons["event_joined_send"])
        app.buttons["event_joined_send"].doubleTap()
        waitForRequest("POST outings/701/chat_messages")
        Thread.sleep(forTimeInterval: 2)
        XCTAssertEqual(requests(matching: "POST outings/701/chat_messages").count, 1, "Un seul message publié")
        screenshot("Après double appui", settle: 0.5)
    }

    func testEN9903_F06_laterPublishesNothingAndGoesBackToTheEvent() {
        joinUnlimitedEvent()
        scrollTo(app.buttons["event_joined_later"])
        app.buttons["event_joined_later"].tap()
        XCTAssertTrue(app.buttons["event_detail_primary_button"].waitForExistence(timeout: 10), "Retour sur la page de l'événement")
        XCTAssertTrue(requests(matching: "POST outings/701/chat_messages").isEmpty, "Rien n'est publié")
        screenshot("Retour sur la page", settle: 1)
    }

    func testEN9903_F07_closeButtonPublishesNothingAndGoesBackToTheEvent() {
        joinUnlimitedEvent()
        element("event_joined_close").tap()
        XCTAssertTrue(app.buttons["event_detail_primary_button"].waitForExistence(timeout: 10), "Retour sur la page de l'événement")
        XCTAssertTrue(requests(matching: "POST outings/701/chat_messages").isEmpty, "Rien n'est publié")
        screenshot("Retour sur la page", settle: 1)
    }

    func testEN9903_F08_longMessageWithEmojiAndLineBreakIsSentAsIs() {
        joinUnlimitedEvent()
        clearMessageField()
        let long = String(repeating: "Bonjour à tous, ravi de vous rencontrer. ", count: 12) + "😊\nÀ samedi !"
        element("event_joined_message").typeText(long)
        scrollTo(app.buttons["event_joined_send"])
        screenshot("Long message", settle: 0.5)
        app.buttons["event_joined_send"].tap()
        let sent = waitForRequest("POST outings/701/chat_messages")
        let content = (sent?.body["chat_message"] as? [String: Any])?["content"] as? String
        XCTAssertEqual(content, long, "Le message est publié tel que saisi")
    }

    func testEN9903_F09_missingFirstNameLeavesNoDanglingPhrase() {
        joinUnlimitedEvent()
        let text = (element("event_joined_message").value as? String) ?? ""
        XCTAssertEqual(text, "Bonjour à tous ! J'ai hâte de vous rencontrer !", "Gabarit sans prénom : \(text)")
        XCTAssertFalse(text.contains("Je m'appelle"), "Pas de « Je m'appelle » sans prénom")
        screenshot("Sans prénom", settle: 0.5)
    }

    func testEN9903_F10_fullEventShowsTheSameScreenWithNoRequestWording() {
        openEvent(role: "visitor", variant: "full")
        app.buttons["event_detail_primary_button"].tap()
        let join = element("event_limited_places_join")
        XCTAssertTrue(join.waitForExistence(timeout: 10), "Modale des places limitées")
        XCTAssertEqual(join.label, "Je m'inscris")
        join.tap()
        XCTAssertTrue(element("event_joined_title").waitForExistence(timeout: 10), "Écran de confirmation")
        XCTAssertTrue(element("event_joined_title").label.hasPrefix("Vous êtes inscrit"), "L'inscription est confirmée : \(element("event_joined_title").label)")
        for word in ["demande envoyée", "transmise", "confirmera"] {
            XCTAssertTrue(labels(containing: word).isEmpty, "L'écran ne doit pas parler de « \(word) »")
        }
        screenshot("Événement complet", settle: 1)
    }

    /// Décision du PM (10 décembre) : la modale ne parle plus de « demande » (le serveur inscrit tout de suite).
    func testEN9903_X1_limitedPlacesModalHasNoRequestWording() {
        openEvent(role: "visitor")
        app.buttons["event_detail_primary_button"].tap()
        XCTAssertTrue(element("event_limited_places_title").waitForExistence(timeout: 10), "Modale des places limitées")
        screenshot("Modale des places limitées", settle: 0.5)
        XCTAssertEqual(element("event_limited_places_title").label, "Places limitées")
        XCTAssertTrue(labels(containing: "Le nombre de places est limité. En vous inscrivant, vous rejoignez la discussion de l'événement.").count >= 1,
                      "Texte de la modale : \(app.staticTexts.allElementsBoundByIndex.map(\.label))")
        XCTAssertFalse(labels(containing: "Un empêchement ? Pensez à vous désinscrire pour laisser votre place.").isEmpty, "Rappel de désinscription conservé")
        XCTAssertEqual(element("event_limited_places_join").label, "Je m'inscris")
        for word in ["demand", "confirme", "sur demande", "notification, SMS"] {
            XCTAssertTrue(labels(containing: word).isEmpty, "La modale ne doit plus parler de « \(word) »")
            XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label CONTAINS[c] %@", word)).count, 0, "Aucun bouton « \(word) »")
        }
    }

    func testEN9903_X2_declineClosesTheModalWithoutRegistering() {
        openEvent(role: "visitor")
        app.buttons["event_detail_primary_button"].tap()
        XCTAssertTrue(element("event_limited_places_decline").waitForExistence(timeout: 10))
        element("event_limited_places_decline").tap()
        XCTAssertTrue(app.buttons["event_detail_primary_button"].waitForExistence(timeout: 6), "Retour sur la page")
        XCTAssertFalse(element("event_limited_places_title").exists)
        XCTAssertTrue(requests(matching: "POST outings/701/users").isEmpty, "Aucune inscription envoyée")
    }
}

// MARK: - EN-9906 · Rassurer sur la page d'un événement

final class EN9906EventPageUITests: EventJourneyUITestCase {

    // N — nominaux

    func testEN9906_N1_visitorSeesGuaranteeContactAndGoodToKnow() {
        openEvent(role: "visitor")
        XCTAssertEqual(app.buttons["event_detail_primary_button"].label, "Participer et rejoindre la discussion")
        scrollTo(element("event_detail_first_time_link"))
        for text in ["La garantie conviviale", "Gratuit", "Inclusif", "Rencontres conviviales", "Première fois ?"] {
            XCTAssertFalse(labels(containing: text).isEmpty, "« \(text) » doit être affiché")
        }
        XCTAssertTrue(element("event_detail_contact_organizer").exists, "« Contacter l'organisateur »")
        screenshot("Garantie conviviale", settle: 0.5)
        scrollTo(element("event_detail_sheet_going-alone"))
        XCTAssertTrue(app.staticTexts["Bon à savoir"].exists, "Bloc « Bon à savoir »")
        screenshot("Bon à savoir")
    }

    /// Recette P11 / P12 : « Samedi 15 juin » (mois en minuscules) et des initiales à la place des pastilles vides.
    func testEN9906_N7_dateHasALowercaseMonthAndMembersShowInitials() {
        openEvent(role: "visitor")
        XCTAssertFalse(labels(containing: "Samedi 15 juin").isEmpty, "Date au format « Samedi 15 juin »")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Juin'")).allElementsBoundByIndex.isEmpty,
                      "Pas de majuscule au mois")
        XCTAssertFalse(labels(containing: "4 participants").isEmpty, "Ligne des participants")
        // Les initiales (AM, BD) sont masquées à VoiceOver : on les juge sur la capture.
        screenshot("Date et participants", settle: 0.5)
    }

    /// Spec : « dans ce bloc, sous les engagements, un bandeau « Première fois ? » », puis « Contacter l'organisateur ».
    func testEN9906_N5_firstTimeBannerIsBelowTheThreeGuarantees() {
        openEvent(role: "visitor")
        scrollTo(element("event_detail_contact_organizer"))
        let lastGuarantee = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Moment de partage")).firstMatch
        let banner = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", "Première fois ?")).firstMatch
        XCTAssertTrue(lastGuarantee.exists, "Dernier engagement affiché")
        XCTAssertTrue(banner.exists, "Bandeau affiché")
        XCTAssertGreaterThan(banner.frame.minY, lastGuarantee.frame.minY, "Le bandeau est sous les engagements")
        XCTAssertGreaterThan(element("event_detail_contact_organizer").frame.minY, banner.frame.minY,
                             "« Contacter l'organisateur » est sous le bandeau")
        screenshot("Bandeau sous les engagements", settle: 0.5)
    }

    /// Décision du PM (10 décembre) : les libellés de la maquette font foi pour les trois engagements.
    func testEN9906_X1_guaranteeWordingMatchesTheMockup() {
        openEvent(role: "visitor")
        scrollTo(element("event_detail_first_time_link"))
        screenshot("Textes des engagements", settle: 0.5)
        XCTAssertFalse(labels(containing: "Aucune inscription payante").isEmpty, "Maquette : « Gratuit · Aucune inscription payante »")
        XCTAssertFalse(labels(containing: "Tout le monde est bienvenu").isEmpty, "Maquette : « Inclusif · Tout le monde est bienvenu »")
        XCTAssertFalse(labels(containing: "Moment de partage et d'échanges dans la bonne humeur").isEmpty,
                       "Maquette : « Rencontres conviviales · Moment de partage et d'échanges dans la bonne humeur »")
    }

    /// Décision du PM : un fond de barre apparaît dès que la page défile, pour que les boutons du haut ne recouvrent pas le texte.
    func testEN9906_N5_topBarGetsABackgroundAsSoonAsThePageScrolls() {
        openEvent(role: "visitor")
        XCTAssertEqual(element("event_detail_top_bar_state").label, "top", "En haut de page : boutons flottants sans fond")
        app.swipeUp()
        XCTAssertTrue(NSPredicate(format: "label == 'scrolled'").evaluate(with: element("event_detail_top_bar_state"))
                      || element("event_detail_top_bar_state").waitForExistence(timeout: 2), "Marqueur présent")
        let scrolled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'scrolled'"),
                                                 object: element("event_detail_top_bar_state"))
        XCTAssertEqual(XCTWaiter().wait(for: [scrolled], timeout: 4), .completed, "Après défilement : fond de barre affiché")
        screenshot("Barre du haut avec fond", settle: 0.5)
        app.swipeDown()
        app.swipeDown()
        let top = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == 'top'"), object: element("event_detail_top_bar_state"))
        XCTAssertEqual(XCTWaiter().wait(for: [top], timeout: 4), .completed, "Retour en haut : le fond disparaît")
    }

    func testEN9906_N2a_writeButtonOpensThePrivateConversation() {
        openEvent(role: "visitor")
        element("event_detail_write").tap()
        let request = waitForRequest("POST conversations")
        XCTAssertEqual("\((request?.body["conversation"] as? [String: Any])?["user_id"] ?? "")", "2", "Conversation avec l'organisateur (id 2)")
        screenshot("Conversation privée", settle: 1.5)
    }

    /// Retour d'Alex (10 décembre) : le lien « Contacter l'organisateur » est aussi dans « Avant l'événement » (inscrit).
    func testEN9906_N2c_contactOrganizerLinkInBeforeTheEventOpensThePrivateConversation() {
        openEvent(role: "member")
        scrollTo(element("event_detail_contact_organizer"))
        element("event_detail_contact_organizer").tap()
        let request = waitForRequest("POST conversations")
        XCTAssertEqual("\((request?.body["conversation"] as? [String: Any])?["user_id"] ?? "")", "2", "Même conversation que « Écrire »")
        screenshot("Conversation privée depuis Avant l'événement", settle: 1.5)
    }

    /// Retour d'Alex (10 décembre) : le bouton du bas flotte sans bandeau blanc et la page garde de la place en
    /// fin de défilement, pour que le dernier bloc passe au-dessus de lui.
    func testEN9906_N6_bottomButtonFloatsAndTheLastBlockScrollsAboveIt() {
        openEvent(role: "visitor")
        for _ in 0..<12 { app.swipeUp() }
        let button = app.buttons["event_detail_primary_button"]
        let lastRow = element("event_detail_sheet_faq")
        XCTAssertTrue(lastRow.exists, "Dernière ligne du « Bon à savoir »")
        XCTAssertLessThanOrEqual(lastRow.frame.maxY, button.frame.minY + 1, "La fin de la page passe au-dessus du bouton")
        screenshot("Fin de page au-dessus du bouton", settle: 0.5)
    }

    func testEN9906_N2b_contactOrganizerLinkOpensTheSamePrivateConversation() {
        openEvent(role: "visitor")
        scrollTo(element("event_detail_contact_organizer"))
        element("event_detail_contact_organizer").tap()
        let request = waitForRequest("POST conversations")
        XCTAssertEqual("\((request?.body["conversation"] as? [String: Any])?["user_id"] ?? "")", "2", "Même conversation que « Écrire »")
        screenshot("Conversation privée", settle: 1.5)
    }

    func testEN9906_N3_shareInTheHeaderOpensTheSystemShareSheet() {
        openEvent(role: "visitor")
        XCTAssertTrue(element("event_detail_share").isHittable, "Partager est dans l'en-tête")
        element("event_detail_share").tap()
        let sheet = app.otherElements["ActivityListView"]
        XCTAssertTrue(sheet.waitForExistence(timeout: 8) || app.buttons["Copier"].waitForExistence(timeout: 2), "Feuille de partage du téléphone")
        screenshot("Feuille de partage", settle: 1)
        XCTAssertTrue(sentRequests.contains { $0.method == "ANALYTICS" && $0.path.contains("Share") }, "Le partage est mesuré : \(sentRequests.filter { $0.method == "ANALYTICS" }.map(\.path))")
    }

    func testEN9906_N4_descriptionHasNoSectionTitle() {
        openEvent(role: "visitor")
        XCTAssertGreaterThan(app.textViews.matching(NSPredicate(format: "label CONTAINS 'Un café pour se rencontrer' OR value CONTAINS 'Un café pour se rencontrer'")).count, 0,
                             "La description est affichée")
        XCTAssertFalse(app.staticTexts["À savoir"].exists, "Pas de titre « À savoir » au-dessus de la description")
        screenshot("Description", settle: 0.5)
    }

    // F — « ça ne marche pas »

    func testEN9906_F01_organizerSeesNoContactNoWriteNoGuaranteeNoGoodToKnow() {
        openEvent(role: "organizer")
        XCTAssertFalse(element("event_detail_write").exists, "Pas d'« Écrire »")
        XCTAssertFalse(element("event_detail_contact_organizer").exists, "Pas de « Contacter l'organisateur »")
        XCTAssertFalse(element("event_detail_first_time_link").exists, "Pas de garantie")
        XCTAssertFalse(element("event_detail_sheet_welcome").exists, "Pas de « Bon à savoir »")
        screenshot("Page organisateur", settle: 1)
    }

    func testEN9906_F02_memberSeesWriteBeforeTheEventAndGoodToKnowButNoGuarantee() {
        openEvent(role: "member")
        XCTAssertTrue(element("event_detail_write").exists, "« Écrire » reste visible pour un inscrit")
        XCTAssertFalse(element("event_detail_first_time_link").exists, "Pas de garantie pour un inscrit")
        scrollTo(element("event_detail_before_title"))
        XCTAssertTrue(element("event_detail_before_title").exists, "Encart « Avant l'événement »")
        XCTAssertTrue(element("event_detail_contact_organizer").exists, "« Contacter l'organisateur » dans « Avant l'événement »")
        XCTAssertGreaterThan(element("event_detail_contact_organizer").frame.minY, element("event_detail_before_title").frame.minY,
                             "Le lien est sous le titre de l'encart")
        scrollTo(element("event_detail_sheet_going-alone"))
        screenshot("Page inscrit", settle: 0.5)
    }

    func testEN9906_F03_privateConversationFailureKeepsTheEventPage() {
        openEvent(role: "visitor", environment: ["UITEST_CONVERSATION_FAILS": "1"])
        element("event_detail_write").tap()
        waitForRequest("POST conversations")
        Thread.sleep(forTimeInterval: 2)
        XCTAssertTrue(app.buttons["event_detail_primary_button"].exists, "On reste sur la page de l'événement")
        XCTAssertEqual(app.state, .runningForeground, "L'app ne plante pas")
        screenshot("Conversation impossible", settle: 0.5)
    }

    func testEN9906_F04_eventWithoutIdentifiedOrganizerHidesWriteAndContact() {
        openEvent(role: "visitor", variant: "no_author")
        XCTAssertFalse(element("event_detail_write").exists, "Pas d'« Écrire » sans organisateur")
        XCTAssertFalse(element("event_detail_contact_organizer").exists, "Pas de « Contacter l'organisateur » sans organisateur")
        screenshot("Sans organisateur", settle: 1)
    }

    /// Décision du PM : une fois l'événement passé, plus de « Avant l'événement », de « Bon à savoir »,
    /// de « Se désinscrire » ni de « Quitter l'événement » pour un inscrit ; « Écrire » reste.
    func testEN9906_F05_endedEventHidesBeforeTheEventGoodToKnowAndLeavingForAMember() {
        openEvent(role: "member", variant: "past", expectPage: false)
        XCTAssertTrue(element("event_detail_title").waitForExistence(timeout: 15), "La page s'affiche")
        XCTAssertFalse(element("event_detail_before_title").exists, "Pas d'« Avant l'événement »")
        XCTAssertFalse(element("event_detail_sheet_welcome").exists, "Pas de « Bon à savoir »")
        XCTAssertFalse(app.buttons["event_detail_primary_button"].exists, "Pas de « Quitter l'événement »")
        XCTAssertTrue(labels(containing: "Se désinscrire").isEmpty, "Pas de « Se désinscrire »")
        XCTAssertTrue(element("event_detail_write").exists, "« Écrire » reste")
        XCTAssertEqual(app.state, .runningForeground)
        screenshot("Événement passé, inscrit", settle: 1)
    }

    func testEN9906_F05b_endedEventHidesGoodToKnowAndContactForAVisitor() {
        openEvent(role: "visitor", variant: "past")
        XCTAssertFalse(element("event_detail_sheet_welcome").exists, "Pas de « Bon à savoir »")
        XCTAssertFalse(element("event_detail_contact_organizer").exists, "Pas de « Contacter l'organisateur »")
        XCTAssertTrue(element("event_detail_write").exists, "« Écrire » reste")
        screenshot("Événement passé, visiteur", settle: 1)
    }

    func testEN9906_F06_fullEventStillOffersToJoinWithoutRequestWording() {
        openEvent(role: "visitor", variant: "full")
        XCTAssertEqual(app.buttons["event_detail_primary_button"].label, "Participer et rejoindre la discussion")
        for word in ["demande envoyée", "en attente", "transmise"] {
            XCTAssertTrue(labels(containing: word).isEmpty, "La page ne doit pas parler de « \(word) »")
        }
        screenshot("Événement complet", settle: 1)
    }

    func testEN9906_F07_shareIsNoLongerInTheSettingsMenu() {
        openEvent(role: "member")
        element("event_detail_settings").tap()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertFalse(app.staticTexts["Partager l'événement"].exists, "Le menu ⚙ ne propose plus « Partager »")
        screenshot("Menu paramètres", settle: 0.5)
    }

    func testEN9906_F08_doubleTapOnASheetOpensItOnce() {
        openEvent(role: "visitor")
        scrollTo(element("event_detail_sheet_welcome"))
        element("event_detail_sheet_welcome").doubleTap()
        XCTAssertTrue(app.buttons["event_sheet_back_to_event"].waitForExistence(timeout: 6), "La fiche s'ouvre")
        app.buttons["event_sheet_back_to_event"].tap()
        XCTAssertTrue(app.buttons["event_detail_primary_button"].waitForExistence(timeout: 6), "Un seul retour ramène à la page")
        XCTAssertFalse(app.buttons["event_sheet_back_to_event"].exists, "Pas de seconde fiche empilée")
        screenshot("Retour après double appui", settle: 1)
    }

    /// Décision du PM : l'échec de chargement affiche l'écran d'erreur standard (« Erreur serveur », « Réessayer »)
    /// et non une page vide. La feuille d'erreur de l'app passe par-dessus ; derrière, la page garde le même message.
    func testEN9906_F09_eventDetailLoadFailureShowsTheStandardErrorScreenNotABlankPage() {
        openEvent(role: "visitor", variant: "load_fails", expectPage: false)
        XCTAssertTrue(app.buttons["Réessayer"].firstMatch.waitForExistence(timeout: 15), "Feuille d'erreur standard avec « Réessayer »")
        XCTAssertTrue(app.staticTexts["Erreur serveur"].firstMatch.exists, "Titre « Erreur serveur »")
        screenshot("Feuille d'erreur standard", settle: 0.5)
        app.buttons["Fermer"].firstMatch.tap()
        XCTAssertTrue(element("event_detail_error_title").waitForExistence(timeout: 6), "Derrière la feuille, la page n'est pas vide")
        XCTAssertEqual(element("event_detail_error_title").label, "Erreur serveur")
        XCTAssertFalse(element("event_detail_first_time_link").exists, "Pas de bloc fantôme")
        XCTAssertFalse(element("event_detail_sheet_welcome").exists, "Pas de bloc fantôme")
        screenshot("Page en erreur après fermeture", settle: 0.5)
        XCTAssertEqual(app.state, .runningForeground, "L'app ne plante pas")
    }

    func testEN9906_F09b_retryOnThePageReloadsTheEvent() {
        openEvent(role: "visitor", variant: "load_fails", expectPage: false)
        XCTAssertTrue(app.buttons["Fermer"].firstMatch.waitForExistence(timeout: 15))
        app.buttons["Fermer"].firstMatch.tap()
        XCTAssertTrue(app.buttons["event_detail_error_retry"].waitForExistence(timeout: 6), "« Réessayer » sur la page")
        let before = requests(matching: "GET outings/701").count
        app.buttons["event_detail_error_retry"].tap()
        Thread.sleep(forTimeInterval: 2)
        XCTAssertGreaterThan(requests(matching: "GET outings/701").count, before, "« Réessayer » relance le chargement")
    }

    func testEN9906_F09c_retryOnTheErrorSheetReloadsTheEvent() {
        openEvent(role: "visitor", variant: "load_fails", expectPage: false)
        XCTAssertTrue(app.buttons["Réessayer"].firstMatch.waitForExistence(timeout: 15))
        let before = requests(matching: "GET outings/701").count
        app.buttons["Réessayer"].firstMatch.tap()
        Thread.sleep(forTimeInterval: 3)
        XCTAssertGreaterThan(requests(matching: "GET outings/701").count, before,
                             "« Réessayer » de la feuille relance le chargement. Envoyées : \(sentRequests.map(\.signature))")
    }

    func testEN9906_F10_goodToKnowListsTheFiveSheetsInOrder() {
        openEvent(role: "visitor")
        scrollTo(element("event_detail_sheet_faq"))
        let frames = Self.sheetIds.map { element("event_detail_sheet_\($0)").frame.minY }
        XCTAssertEqual(frames, frames.sorted(), "Ordre : bienvenu·e, comment ça se passe, espace bienveillant, seul·e, questions fréquentes")
        XCTAssertEqual(Set(frames).count, 5, "Aucune ligne en double")
        let rows = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'event_detail_sheet_'")).count
        XCTAssertEqual(rows, 5, "Cinq fiches livrées, « Questions fréquentes » comprise")
        screenshot("Fiches listées")
    }
}

// MARK: - EN-9912 · Fiches de contenu du participant

final class EN9912SheetsUITests: EventJourneyUITestCase {

    // N — nominaux

    func testEN9912_N1_everySheetOpensFullScreenWithKickerTitleAndContent() {
        openEvent(role: "visitor")
        for id in Self.sheetIds {
            scrollTo(element("event_detail_sheet_\(id)"))
            element("event_detail_sheet_\(id)").tap()
            XCTAssertTrue(element("event_sheet_\(id)").waitForExistence(timeout: 6), "Titre de la fiche \(id)")
            XCTAssertTrue(app.buttons["event_sheet_back"].exists, "Barre avec retour")
            let minutes = Self.sheetReadMinutes[id] ?? 0
            XCTAssertFalse(labels(containing: "Fiche · \(minutes) min de lecture").isEmpty, "Mention « Fiche · \(minutes) min de lecture » pour \(id)")
            XCTAssertGreaterThan(app.staticTexts.count, id == "faq" ? 3 : 5, "Contenu de la fiche \(id)")
            screenshot("Fiche \(id)", settle: 0.5)
            app.buttons["event_sheet_back_to_event"].tap()
            XCTAssertTrue(app.buttons["event_detail_primary_button"].waitForExistence(timeout: 6))
        }
    }

    func testEN9912_N2_backReturnsToTheOriginScreenFromBothButtons() {
        openEvent(role: "visitor")
        scrollTo(element("event_detail_sheet_safe-space"))
        element("event_detail_sheet_safe-space").tap()
        XCTAssertTrue(app.buttons["event_sheet_back"].waitForExistence(timeout: 6))
        app.buttons["event_sheet_back"].tap()
        XCTAssertTrue(app.buttons["event_detail_primary_button"].waitForExistence(timeout: 6), "La flèche ramène à l'événement")
        scrollTo(element("event_detail_sheet_safe-space"))
        element("event_detail_sheet_safe-space").tap()
        XCTAssertTrue(app.buttons["event_sheet_back_to_event"].waitForExistence(timeout: 6))
        app.buttons["event_sheet_back_to_event"].tap()
        XCTAssertTrue(app.buttons["event_detail_primary_button"].waitForExistence(timeout: 6), "« Retour à l'événement » aussi")
        screenshot("Retour à l'événement", settle: 0.5)
    }

    func testEN9912_N3_howItWorksOpensOnTheEverybodyIsWelcomeBanner() {
        openEvent(role: "visitor")
        scrollTo(element("event_detail_sheet_how-it-works"))
        element("event_detail_sheet_how-it-works").tap()
        XCTAssertTrue(element("event_sheet_how-it-works").waitForExistence(timeout: 6))
        XCTAssertFalse(labels(containing: "Tout le monde est le bienvenu").isEmpty, "Encart « Tout le monde est le bienvenu »")
        screenshot("Comment ça se passe", settle: 0.5)
    }

    func testEN9912_N4_deepLinkOpensTheSheetAndIsMeasured() {
        launchWithLink("/app/event-sheets/safe-space")
        XCTAssertTrue(element("event_sheet_safe-space").waitForExistence(timeout: 15), "La fiche s'ouvre par son lien profond")
        XCTAssertTrue(sentRequests.contains { $0.method == "ANALYTICS" && $0.path.hasSuffix("safe_space") }, "L'ouverture est mesurée : \(sentRequests.filter { $0.method == "ANALYTICS" })")
        screenshot("Fiche ouverte par lien profond", settle: 0.5)
    }

    func testEN9912_N5_everyRowHasItsOwnIconAndReadingTimeInTheCatalogOrder() {
        openEvent(role: "visitor")
        scrollTo(element("event_detail_sheet_faq"))
        for id in Self.sheetIds {
            let row = element("event_detail_sheet_\(id)")
            XCTAssertTrue(row.exists, "Ligne \(id)")
            XCTAssertTrue(row.label.contains("min de lecture"), "Durée dans la ligne \(id) : \(row.label)")
            XCTAssertGreaterThan(row.images.count, 0, "Icône propre à la fiche \(id)")
        }
        screenshot("Icônes des fiches")
    }

    /// Fiche « Questions fréquentes » (textes fournis par le PM le 10 décembre) : sept questions repliables,
    /// la première est dépliée à l'ouverture.
    func testEN9912_N6_faqSheetShowsTheSevenQuestionsWithTheFirstAnswerOpen() {
        openEvent(role: "visitor")
        scrollTo(element("event_detail_sheet_faq"))
        element("event_detail_sheet_faq").tap()
        XCTAssertTrue(element("event_sheet_faq").waitForExistence(timeout: 6))
        XCTAssertEqual(element("event_sheet_faq").label, "Vos questions avant l'événement")
        for index in 0..<7 {
            XCTAssertTrue(element("event_sheet_faq_question_\(index)").exists, "Question \(index + 1)")
        }
        XCTAssertEqual(element("event_sheet_faq_question_0").label, "C'est gratuit ?")
        XCTAssertEqual(element("event_sheet_faq_question_6").label, "Je n'ai pas de smartphone ou je ne suis pas très à l'aise avec l'application.")
        XCTAssertFalse(labels(containing: "Oui, les événements Entourage sont gratuits.").isEmpty, "Première réponse dépliée")
        screenshot("Questions fréquentes", settle: 0.5)
        element("event_sheet_faq_question_1").tap()
        XCTAssertFalse(labels(containing: "Ce n'est pas obligatoire.").isEmpty, "La deuxième réponse se déplie")
        XCTAssertTrue(labels(containing: "Oui, les événements Entourage sont gratuits.").isEmpty, "La première se replie")
        XCTAssertFalse(labels(containing: "Posez-la à l'organisateur").isEmpty, "Encadré « Une autre question ? »")
        screenshot("Deuxième réponse dépliée", settle: 0.5)
    }

    /// Photos ajoutées par le PM dans la maquette (10 décembre) : quatre fiches ont une photo de 180 pt en tête,
    /// la fiche « Questions fréquentes » n'en a pas.
    func testEN9912_N8_fourSheetsStartWithA180PointPhotoAndTheFaqHasNone() {
        openEvent(role: "visitor")
        for id in Self.sheetIds {
            scrollTo(element("event_detail_sheet_\(id)"))
            element("event_detail_sheet_\(id)").tap()
            XCTAssertTrue(element("event_sheet_\(id)").waitForExistence(timeout: 6), "Fiche \(id)")
            let photo = element("event_sheet_hero")
            if id == "faq" {
                XCTAssertFalse(photo.exists, "Pas de photo sur la fiche « Questions fréquentes »")
            } else {
                XCTAssertTrue(photo.waitForExistence(timeout: 4), "Photo en tête de la fiche \(id)")
                XCTAssertEqual(photo.frame.height, 180, accuracy: 1, "Photo de 180 pt sur la fiche \(id)")
                XCTAssertFalse(photo.label.isEmpty, "Description de la photo pour VoiceOver sur la fiche \(id)")
                screenshot("Photo de la fiche \(id)", settle: 0.5)
            }
            app.buttons["event_sheet_back_to_event"].tap()
            XCTAssertTrue(app.buttons["event_detail_primary_button"].waitForExistence(timeout: 6))
        }
    }

    /// « Comment ça se passe » se termine par un bloc « Questions fréquentes » qui mène à la fiche du même nom.
    func testEN9912_N7_howItWorksLinksToTheFaqSheetAndComesBack() {
        openEvent(role: "visitor")
        scrollTo(element("event_detail_sheet_how-it-works"))
        element("event_detail_sheet_how-it-works").tap()
        XCTAssertTrue(element("event_sheet_how-it-works").waitForExistence(timeout: 6))
        scrollTo(element("event_sheet_link_faq_0"))
        XCTAssertEqual(element("event_sheet_link_faq_0").label, "C'est gratuit ?")
        XCTAssertEqual(element("event_sheet_link_faq_1").label, "Et si je ne parle pas bien français ?")
        screenshot("Bloc questions fréquentes", settle: 0.5)
        element("event_sheet_link_faq_1").tap()
        XCTAssertTrue(element("event_sheet_faq").waitForExistence(timeout: 6), "La fiche FAQ s'ouvre")
        XCTAssertEqual(app.buttons["event_sheet_back_to_event"].label, "Retour à la fiche")
        app.buttons["event_sheet_back_to_event"].tap()
        XCTAssertTrue(element("event_sheet_how-it-works").waitForExistence(timeout: 6), "Retour sur « Comment ça se passe »")
    }

    /// « Écrire à l'équipe Entourage » ouvre une conversation privée avec le contact Entourage (décision du PM).
    func testEN9912_N8_writeToTheTeamOpensThePrivateConversationWithTheEntourageContact() {
        openEvent(role: "visitor", environment: ["UITEST_MODERATOR": "1"])
        scrollTo(element("event_detail_sheet_safe-space"))
        element("event_detail_sheet_safe-space").tap()
        XCTAssertTrue(element("event_sheet_safe-space").waitForExistence(timeout: 6))
        XCTAssertTrue(app.buttons["event_sheet_write_team"].waitForExistence(timeout: 8), "Bouton « Écrire à l'équipe Entourage »")
        XCTAssertEqual(app.buttons["event_sheet_write_team"].label, "Écrire à l'équipe Entourage")
        screenshot("Écrire à l'équipe Entourage", settle: 0.5)
        app.buttons["event_sheet_write_team"].tap()
        let request = waitForRequest("POST conversations")
        XCTAssertEqual("\((request?.body["conversation"] as? [String: Any])?["user_id"] ?? "")", "3", "Conversation avec le contact Entourage (id 3)")
        screenshot("Conversation avec l'équipe", settle: 1.5)
    }

    func testEN9912_N9_noEntourageContactHidesTheWriteToTheTeamButton() {
        openEvent(role: "visitor")
        scrollTo(element("event_detail_sheet_safe-space"))
        element("event_detail_sheet_safe-space").tap()
        XCTAssertTrue(element("event_sheet_safe-space").waitForExistence(timeout: 6))
        Thread.sleep(forTimeInterval: 3)
        XCTAssertFalse(app.buttons["event_sheet_write_team"].exists, "Sans contact Entourage connu, le bouton est masqué (jamais de mail)")
        XCTAssertTrue(app.buttons["event_sheet_back_to_event"].exists)
        screenshot("Sans contact Entourage", settle: 0.5)
    }

    // F — « ça ne marche pas »

    func testEN9912_F01_deepLinkWithUnknownIdentifierIsIgnored() {
        launchWithLink("/app/event-sheets/does-not-exist", expectTabBar: true)
        Thread.sleep(forTimeInterval: 6)
        XCTAssertFalse(app.buttons["event_sheet_back"].exists, "Aucune fiche vide")
        XCTAssertTrue(app.tabBars.firstMatch.exists, "On reste sur l'accueil")
        screenshot("Identifiant inconnu", settle: 0.5)
    }

    func testEN9912_F02_deepLinkToAnOrganizerSheetNotDeliveredIsIgnored() {
        launchWithLink("/app/event-sheets/remind-event", expectTabBar: true)
        Thread.sleep(forTimeInterval: 6)
        XCTAssertFalse(app.buttons["event_sheet_back"].exists, "Fiche du créateur non livrée : ignorée")
        XCTAssertTrue(app.tabBars.firstMatch.exists)
        screenshot("Fiche du créateur", settle: 0.5)
    }

    func testEN9912_F03_deepLinkWithoutIdentifierIsIgnored() {
        launchWithLink("/app/event-sheets", expectTabBar: true)
        Thread.sleep(forTimeInterval: 6)
        XCTAssertFalse(app.buttons["event_sheet_back"].exists)
        XCTAssertTrue(app.tabBars.firstMatch.exists)
        screenshot("Sans identifiant", settle: 0.5)
    }

    func testEN9912_F04_deepLinkWhileLoggedOut() throws {
        throw XCTSkip("Le faux backend connecte toujours un utilisateur : le cas « app non connectée » ne se rejoue qu'à la main ou avec l'écran de connexion réel.")
    }

    func testEN9912_F05a_sheetInGermanShowsTranslatedTitleOrFrenchFallbackNeverAKey() {
        launchWithLink("/app/event-sheets/welcome", language: "de", locale: "de_DE")
        XCTAssertTrue(element("event_sheet_welcome").waitForExistence(timeout: 15), "La fiche s'ouvre en allemand")
        XCTAssertEqual(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'event_'")).count, 0, "Aucune clé de traduction brute")
        XCTAssertFalse(element("event_sheet_welcome").label.isEmpty, "Titre non vide")
        screenshot("Fiche en allemand", settle: 0.5)
    }

    func testEN9912_F05b_sheetInArabicShowsTranslatedTitleOrFrenchFallbackNeverAKey() {
        launchWithLink("/app/event-sheets/welcome", language: "ar", locale: "ar_SA")
        XCTAssertTrue(element("event_sheet_welcome").waitForExistence(timeout: 15), "La fiche s'ouvre en arabe")
        XCTAssertEqual(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'event_'")).count, 0, "Aucune clé de traduction brute")
        XCTAssertFalse(element("event_sheet_welcome").label.isEmpty, "Titre non vide")
        // Fiche non traduite (repli en français) : mise en page et texte alignés à gauche, retour à gauche.
        let width = app.windows.firstMatch.frame.width
        XCTAssertLessThan(element("event_sheet_welcome").frame.minX, width * 0.2, "Titre aligné à gauche")
        XCTAssertLessThan(app.buttons["event_sheet_back"].frame.minX, width * 0.2, "Retour à gauche")
        screenshot("Fiche en arabe", settle: 0.5)
    }

    func testEN9912_F06_sheetStaysReadableAtTheLargestTextSize() {
        launchWithLink("/app/event-sheets/going-alone",
                       extraArguments: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        XCTAssertTrue(element("event_sheet_going-alone").waitForExistence(timeout: 15))
        screenshot("Texte agrandi, haut", settle: 0.5)
        XCTAssertTrue(app.buttons["event_sheet_back"].isHittable, "Retour atteignable")
        scrollTo(app.buttons["event_sheet_back_to_event"])
        screenshot("Texte agrandi, bas")
    }

    func testEN9912_F07_backFromADeepLinkClosesTheSheetCleanly() {
        launchWithLink("/app/event-sheets/welcome")
        XCTAssertTrue(element("event_sheet_welcome").waitForExistence(timeout: 15))
        app.buttons["event_sheet_back"].tap()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 6), "Retour à l'accueil")
        XCTAssertFalse(element("event_sheet_welcome").exists)
        screenshot("Retour à l'accueil", settle: 0.5)
    }

    /// Décision du PM : « Retour à l'événement » seulement depuis la page d'un événement ; par un lien profond, « Fermer ».
    func testEN9912_F07b_sheetOpenedByALinkOffersCloseInsteadOfBackToTheEvent() {
        launchWithLink("/app/event-sheets/welcome")
        XCTAssertTrue(element("event_sheet_welcome").waitForExistence(timeout: 15))
        XCTAssertEqual(app.buttons["event_sheet_back_to_event"].label, "Fermer")
        XCTAssertTrue(labels(containing: "Retour à l'événement").isEmpty)
        screenshot("Fiche ouverte par lien : Fermer", settle: 0.5)
        app.buttons["event_sheet_back_to_event"].tap()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 6), "« Fermer » ramène à l'accueil")
    }

    func testEN9912_F07c_sheetOpenedFromTheEventPageKeepsBackToTheEvent() {
        openEvent(role: "visitor")
        scrollTo(element("event_detail_sheet_welcome"))
        element("event_detail_sheet_welcome").tap()
        XCTAssertTrue(element("event_sheet_welcome").waitForExistence(timeout: 6))
        XCTAssertEqual(app.buttons["event_sheet_back_to_event"].label, "Retour à l'événement")
    }

    func testEN9912_F08_openingASheetFromTheEventPageIsMeasured() {
        openEvent(role: "visitor")
        scrollTo(element("event_detail_sheet_how-it-works"))
        element("event_detail_sheet_how-it-works").tap()
        XCTAssertTrue(element("event_sheet_how-it-works").waitForExistence(timeout: 6))
        XCTAssertTrue(sentRequests.contains { $0.method == "ANALYTICS" && $0.path.hasSuffix("how_it_works") }, "Mesure d'ouverture : \(sentRequests.filter { $0.method == "ANALYTICS" })")
        XCTAssertEqual(sentRequests.filter { $0.method == "ANALYTICS" && $0.path.hasSuffix("how_it_works") }.count, 1, "Une seule mesure par ouverture")
    }

    func testEN9912_F09_secondSheetShowsItsOwnContent() {
        openEvent(role: "visitor")
        scrollTo(element("event_detail_sheet_welcome"))
        element("event_detail_sheet_welcome").tap()
        XCTAssertTrue(element("event_sheet_welcome").waitForExistence(timeout: 6))
        app.buttons["event_sheet_back_to_event"].tap()
        XCTAssertTrue(app.buttons["event_detail_primary_button"].waitForExistence(timeout: 6))
        scrollTo(element("event_detail_sheet_going-alone"))
        element("event_detail_sheet_going-alone").tap()
        XCTAssertTrue(element("event_sheet_going-alone").waitForExistence(timeout: 6), "Titre de la seconde fiche")
        XCTAssertFalse(element("event_sheet_welcome").exists, "Rien de la première fiche")
        XCTAssertFalse(labels(containing: "Fiche · 2 min de lecture").isEmpty)
        screenshot("Seconde fiche", settle: 0.5)
    }

    func testEN9912_F10_sheetHasTheSameContentForAVisitorAndForAMember() {
        openEvent(role: "visitor")
        scrollTo(element("event_detail_sheet_safe-space"))
        element("event_detail_sheet_safe-space").tap()
        XCTAssertTrue(element("event_sheet_safe-space").waitForExistence(timeout: 6))
        let visitorLabels = app.staticTexts.allElementsBoundByIndex.map(\.label)
        screenshot("Fiche vue par le visiteur", settle: 0.5)
        app.terminate()

        openEvent(role: "member")
        scrollTo(element("event_detail_sheet_safe-space"))
        element("event_detail_sheet_safe-space").tap()
        XCTAssertTrue(element("event_sheet_safe-space").waitForExistence(timeout: 6))
        let memberLabels = app.staticTexts.allElementsBoundByIndex.map(\.label)
        screenshot("Fiche vue par l'inscrit", settle: 0.5)
        XCTAssertEqual(visitorLabels, memberLabels, "Même contenu quel que soit le rôle")
    }
}
