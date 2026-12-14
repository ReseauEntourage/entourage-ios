#if DEBUG
import Foundation

/// Faux backend en mémoire, utilisé par les tests (unitaires et UI) et par le mode `-UITestMode`.
///
/// Il est branché sur `NetworkManager` via `StubURLProtocol` : aucun appel ne part vers le vrai serveur.
/// Il sert un `home/summary` configurable (fake data), répond aux routes du parcours de bienvenue
/// et enregistre chaque requête pour que les tests puissent vérifier "où ça part".
final class StubBackend {
    static let shared = StubBackend()

    struct RecordedRequest {
        let method: String
        /// Chemin sans le préfixe `/api/v1/` ni le query string (ex. `users/onboarding_step_skipped`).
        let path: String
        let body: [String: Any]
        /// Query string brute (ex. `period=future&interest_list=sport`), sans le token.
        var query: String = ""

        var signature: String { "\(method) \(path)" }
    }

    private let lock = NSLock()
    private var storedEvents: [String] = []
    private var storedRequests: [RecordedRequest] = []
    /// Messages postés dans la conversation de test (relus au rechargement de l'écran).
    private var storedConversationMessages: [[String: Any]] = []
    private var nextCreatedId = 9000
    /// Objets créés pendant le scénario, relus par leur détail (`GET contributions/9001`…).
    private var storedCreated: [String: [String: Any]] = [:]

    /// Si renseigné, chaque requête est aussi écrite (une ligne JSON) dans ce fichier :
    /// c'est ainsi que le process XCUITest lit ce que l'app a réellement envoyé.
    var requestLogURL: URL?

    /// Délai artificiel avant la réponse du `POST users/onboarding_step_skipped` (serveur lent simulé).
    /// Sert à vérifier que l'interface n'attend pas le serveur pour afficher l'étape "Passée".
    var skipResponseDelay: TimeInterval = 0

    /// Si vrai, `home/summary` renvoie `user.onboarding_journey` (backend qui porte l'état du parcours) ;
    /// sinon le faux backend se comporte comme l'ancien : le champ est absent.
    var emitsOnboardingJourney = false
    /// Faux erreur serveur sur `POST users/onboarding_journey_hidden`.
    var failsJourneyHidden = false
    private var storedJourneyHidden = false
    /// Parcours déjà masqué par l'utilisateur au lancement (backend qui porte l'état) : `UITEST_JOURNEY_HIDDEN=1`.
    func presetJourneyHidden() {
        lock.lock(); defer { lock.unlock() }
        storedJourneyHidden = true
        emitsOnboardingJourney = true
    }
    /// Fausse erreur serveur sur `POST outings/701/chat_messages` (message de bienvenue après l'inscription) :
    /// `UITEST_EVENT_CHAT_FAILS=1`.
    var failsEventChatMessage = false

    /// Événements renvoyés par `GET outings` (liste découverte, écran de fin d'onboarding) : `UITEST_OUTINGS`.
    var outingsScenario: OutingsScenario = .none

    /// Section « Événements à venir » de la home (EN-9939). Chaque liste est un tableau JSON d'événements (forme de `GET outings`),
    /// `nil` quand la variable n'est pas définie :
    /// - `UITEST_REGISTERED_EVENTS` : réponse de `GET users/me/outings` (inscriptions), page 1 seulement ;
    /// - `UITEST_NEARBY_EVENTS` : réponse de `GET outings` (appel de l'onglet Événements), page 1 seulement ;
    /// - `UITEST_NEARBY_FAILS=1` : `GET outings` répond une erreur serveur ;
    /// - `UITEST_GUIDE=1` : `GET resources` contient la fiche « Organiser un événement » (id 32), déjà lue.
    var registeredOutings: [[String: Any]]?
    var nearbyOutings: [[String: Any]]?
    var failsNearbyOutings = false
    var includesCreateEventGuide = false

    /// Contenus pédagogiques de `GET resources` (`UITEST_PEDAGOS`) : nombre de contenus non lus, précédés d'un contenu déjà lu.
    /// `nil` (défaut) : aucune ressource.
    var pedagoUnreadCount: Int?

    /// Listes d'onglets (groupes, événements, entraide) : `none` (défaut, réponses vides) ou `many` (une page pleine
    /// puis une page courte), par `UITEST_LISTS`. Sert aux tests de pagination.
    var listsScenario: ListsScenario = .none

    /// Rôle de l'utilisateur sur l'événement 701 renvoyé par `GET outings/701` (`UITEST_EVENT_ROLE`) :
    /// `visitor` (défaut), `member` (inscrit) ou `organizer` (organisateur).
    var eventDetailRole: String = "visitor"
    /// Variante de l'événement 701 (`UITEST_EVENT_VARIANT`) : `no_author` (sans organisateur), `past` (jour passé),
    /// `full` (toutes les places prises), `unlimited` (sans limite de places), `load_fails` (le détail répond une erreur serveur).
    var eventVariant: String = ""
    /// Fausse erreur serveur sur `POST outings/701/users` (« Participer ») : `UITEST_EVENT_JOIN_FAILS=1`.
    var failsEventJoin = false
    /// Fausse erreur serveur sur `POST conversations` (« Écrire » à l'organisateur) : `UITEST_CONVERSATION_FAILS=1`.
    var failsConversationCreate = false
    /// Avec un contact Entourage (« modérateur ») dans `home/summary` (`UITEST_MODERATOR=1`) ; sans lui, « Écrire à
    /// l'équipe Entourage » est masqué. Absent par défaut : l'accueil des autres scénarios reste inchangé.
    var hasModerator = false
    /// Identifiant du contact Entourage (« modérateur ») renvoyé par `home/summary`.
    static let moderatorId = 3

    /// Scénario du moteur « Votre prochain pas » (`UITEST_SUGGESTIONS`, voir `NextStepScenario`).
    /// Sans scénario (`none`, défaut), le moteur ne propose rien.
    var nextStepScenario: NextStepScenario = .none
    private var ignoredNextStepIds: [Int] = []

    private init() {}

    // MARK: - État

    func reset(events: [String] = []) {
        lock.lock(); defer { lock.unlock() }
        storedEvents = events
        storedJourneyHidden = false
        emitsOnboardingJourney = false
        failsJourneyHidden = false
        failsEventChatMessage = false
        storedRequests = []
        storedConversationMessages = [Self.firstConversationMessage]
        nextCreatedId = 9000
        storedCreated = [:]
        ignoredNextStepIds = []
        outingsScenario = .none
        listsScenario = .none
        registeredOutings = nil
        nearbyOutings = nil
        failsNearbyOutings = false
        includesCreateEventGuide = false
        if let url = requestLogURL {
            try? Data().write(to: url)
        }
    }

    var events: [String] {
        lock.lock(); defer { lock.unlock() }
        return storedEvents
    }

    var requests: [RecordedRequest] {
        lock.lock(); defer { lock.unlock() }
        return storedRequests
    }

    // MARK: - Fake data

    /// Les noms d'events sont volontairement écrits en dur (contrat backend) et non déduits du code de l'app,
    /// pour que les tests détectent une régression de mapping.
    private static let skippedEventByStep: [String: String] = [
        "welcome_watched": "onboarding.resource.welcome_watched_skipped",
        "webinar_or_first_steps": "onboarding.outing.webinar_or_first_steps_skipped",
        "papotages": "onboarding.outing.papotages_skipped",
        "neighborhood_national": "onboarding.neighborhood.national_skipped"
    ]

    private static let welcomeResourceId = 4242

    func summaryJSON() -> Data {
        let user: [String: Any] = [
            "id": 1,
            "display_name": "Camille Test",
            "meetings_count": 0,
            "chat_messages_count": 0,
            "outing_participations_count": 0,
            "neighborhood_participations_count": 0,
            "past_outing_participations_count": 0,
            "action_creations_count": 0,
            "neighborhood_messages_count": 0,
            "conversation_members_count": 0,
            "recommandations": [Any](),
            "congratulations": [Any](),
            "events": events
        ]
        var summary = user
        lock.lock(); let withModerator = hasModerator; lock.unlock()
        if withModerator {
            summary["moderator"] = ["id": Self.moderatorId, "display_name": "Sophie E."]
        }
        if emitsOnboardingJourney { summary["onboarding_journey"] = onboardingJourneyJSON() }
        return Self.json(["user": summary])
    }

    /// Même forme que `Onboarding::Journey#summary` côté backend (clés de `steps` = argument de `onboarding_step_skipped`).
    private func onboardingJourneyJSON() -> [String: Any] {
        let doneEventsByStep: [String: [String]] = [
            "welcome_watched": ["onboarding.resource.welcome_watched"],
            "neighborhood_national": ["onboarding.neighborhood.national"],
            "webinar_or_first_steps": ["onboarding.outing.webinar_or_first_steps"],
            "papotages": ["onboarding.outing.first_event", "onboarding.outing.papotages"]
        ]
        let current = events
        var steps: [String: String] = [:]
        for (step, doneEvents) in doneEventsByStep {
            if doneEvents.contains(where: current.contains) {
                steps[step] = "done"
            } else if let skipped = Self.skippedEventByStep[step], current.contains(skipped) {
                steps[step] = "skipped"
            } else {
                steps[step] = "todo"
            }
        }
        lock.lock(); let hidden = storedJourneyHidden; lock.unlock()
        let allCrossed = steps.values.allSatisfy { $0 != "todo" }
        let reason: Any
        if hidden { reason = "hidden" } else if allCrossed { reason = "completed" } else { reason = NSNull() }
        return [
            "removed": hidden || allCrossed,
            "removed_reason": reason,
            "steps": steps,
            "done_steps_count": steps.values.filter { $0 == "done" }.count
        ]
    }

    private static func json(_ object: Any) -> Data {
        (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])) ?? Data("{}".utf8)
    }

    // MARK: - Routage

    func handle(_ request: URLRequest) -> (status: Int, data: Data) {
        let method = request.httpMethod ?? "GET"
        let path = Self.normalizedPath(of: request.url)
        let body = Self.readBody(of: request)
        record(RecordedRequest(method: method, path: path, body: body, query: Self.queryWithoutToken(of: request.url)))

        // Détail utilisateur : on renvoie l'utilisateur courant (encodé avec le même Codable que l'app),
        // sinon l'app considère la session invalide et déconnecte.
        if method == "GET", path.range(of: "^users/[0-9]+$", options: .regularExpression) != nil,
           let user = UserDefaults.currentUser,
           let data = try? JSONEncoder().encode(user),
           let object = try? JSONSerialization.jsonObject(with: data) {
            return (200, Self.json(["user": object]))
        }

        // Listes longues (`UITEST_LISTS=many`) : groupes, événements, entraide paginés selon `page` et `per`.
        if method == "GET", listsScenario == .many, let list = pagedList(for: path, request: request) {
            return (200, Self.json(list))
        }

        switch (method, path) {
        case ("GET", "home/summary"):
            return (200, summaryJSON())

        case ("POST", "users/onboarding_step_skipped"):
            guard let step = body["step"] as? String, let event = Self.skippedEventByStep[step] else {
                return (422, Self.json(["error": ["code": "INVALID_STEP", "message": "unknown step"]]))
            }
            addEvent(event)
            return (200, Self.json(["status": "ok"]))

        case ("POST", "users/onboarding_journey_hidden"):
            if failsJourneyHidden {
                return (500, Self.json(["error": ["code": "SERVER_ERROR", "message": "stub failure"]]))
            }
            lock.lock(); storedJourneyHidden = true; lock.unlock()
            return (200, Self.json(["onboarding_journey": onboardingJourneyJSON()]))

        case ("GET", "resources"):
            let guide: [[String: Any]] = includesCreateEventGuide
                ? [["id": 32, "uuid_v2": "uitest-pedago-32", "name": "Organiser un événement", "category": "act", "watched": true,
                    "duration": 3, "body_html": "<p>Guide pour organiser un événement.</p>"]] : []
            guard let unread = pedagoUnreadCount else {
                return (200, guide.isEmpty ? Self.json([String: Any]()) : Self.json(["resources": guide]))
            }
            let read: [[String: Any]] = [["id": 100, "uuid_v2": "uitest-pedago-100", "name": "Contenu déjà lu", "category": "understand",
                                          "watched": true, "duration": 2]]
            let unreadItems: [[String: Any]] = (0..<unread).map { index in
                ["id": 101 + index, "uuid_v2": "uitest-pedago-\(101 + index)", "name": "Contenu à découvrir \(index + 1)",
                 "category": ["understand", "act", "inspire"][index % 3], "watched": false, "duration": 2 + index]
            }
            return (200, Self.json(["resources": read + unreadItems + guide]))

        case ("GET", "users/me/outings") where registeredOutings != nil:
            let page = Self.queryInt("page", in: request) ?? 1
            return (200, Self.json(["outings": page == 1 ? (registeredOutings ?? []) : []]))

        case ("GET", "resources/welcome"):
            let resource: [String: Any] = [
                "id": Self.welcomeResourceId, "uuid_v2": "uitest-welcome", "name": "Vidéo de bienvenue",
                "category": "understand", "watched": false
            ]
            return (200, Self.json(["resource": resource]))

        case ("POST", "resources/\(Self.welcomeResourceId)/users"):
            addEvent("onboarding.resource.welcome_watched")
            return (200, Self.json(["status": "ok"]))

        case ("GET", "neighborhoods/national"):
            return (200, Self.json(["neighborhoods": [Any]()]))

        case ("GET", "outings/firsts_steps"), ("GET", "outings/webinar"), ("GET", "outings/papotages"):
            return (200, Self.json(["outings": [Any]()]))

        case ("GET", "outings"):
            if failsNearbyOutings {
                return (500, Self.json(["error": ["code": "SERVER_ERROR", "message": "stub failure"]]))
            }
            if let nearby = nearbyOutings {
                return (200, Self.json(["outings": (Self.queryInt("page", in: request) ?? 1) == 1 ? nearby : []]))
            }
            return (200, Self.json(["outings": outings(for: request)]))

        case ("POST", "outings/\(Self.otherOutingId)/chat_messages"):
            if failsEventChatMessage {
                return (500, Self.json(["error": ["code": "SERVER_ERROR", "message": "stub failure"]]))
            }
            return (201, Self.json(["chat_message": ["id": 1, "content": "ok"]]))

        // Page d'un événement (improve-event-journey) : l'événement 701 de la zone « Autres » du moteur.
        case ("GET", "outings/\(Self.otherOutingId)"):
            lock.lock(); let role = eventDetailRole; let variant = eventVariant; lock.unlock()
            if variant == "load_fails" {
                return (500, Self.json(["error": ["code": "SERVER_ERROR", "message": "stub failure"]]))
            }
            return (200, Self.json(["outing": Self.fakeEventDetail(id: Self.otherOutingId, role: role, variant: variant)]))

        // « Participer » : le serveur accepte toujours (pas de validation par l'organisateur) ; le détail relu ensuite
        // montre alors l'utilisateur inscrit, et désinscrit après « Quitter ».
        case ("POST", "outings/\(Self.otherOutingId)/users"):
            lock.lock(); let fails = failsEventJoin; lock.unlock()
            if fails {
                return (500, Self.json(["error": ["code": "SERVER_ERROR", "message": "stub failure"]]))
            }
            lock.lock(); eventDetailRole = "member"; lock.unlock()
            return (200, Self.json(["user": ["id": 1, "display_name": "Camille Test", "status": "accepted"]]))

        case ("DELETE", "outings/\(Self.otherOutingId)/users/1"):
            lock.lock(); eventDetailRole = "visitor"; lock.unlock()
            return (200, Self.json(["user": ["id": 1, "status": "cancelled"]]))

        // « Écrire » / « Contacter l'organisateur » : conversation privée (idempotente côté serveur).
        case ("POST", "conversations"):
            lock.lock(); let fails = failsConversationCreate; lock.unlock()
            if fails {
                return (500, Self.json(["error": ["code": "SERVER_ERROR", "message": "stub failure"]]))
            }
            return (201, Self.json(["conversation": conversationJSON()]))


        // --- Moteur « Votre prochain pas » (EN-9473)
        case ("GET", "next_steps/current"):
            return (200, Self.json(["next_step": (currentNextStep() as Any?) ?? NSNull()]))

        case ("GET", "next_steps/others"):
            return (200, Self.json(["next_steps": othersNextSteps()]))

        case ("POST", "next_steps/interactions"):
            return (204, Data())

        case ("POST", _) where path.range(of: "^next_steps/[0-9]+/ignore$", options: .regularExpression) != nil:
            let id = Int(path.split(separator: "/")[1]) ?? 0
            lock.lock(); ignoredNextStepIds.append(id); lock.unlock()
            // `ignoreReturnsNext` : la réponse porte la suivante ; sinon `null` (le client relit `current`).
            let next = nextNextStep(afterIgnoring: id)
            return (200, Self.json(["next_step": ((nextStepScenario.ignoreReturnsNext ? next : nil) as Any?) ?? NSNull()]))

        // --- Référentiels (catégories, rubriques d'entraide, images de la galerie)
        case ("GET", "home/metadata"):
            return (200, Self.json(["tags": [
                "interests": [["id": "activites", "name": "Activités manuelles"], ["id": "animaux", "name": "Animaux"], ["id": "cuisine", "name": "Cuisine"]],
                "sections": [["id": "social", "name": "Temps de partage", "subname": "café, activité..."],
                             ["id": "services", "name": "Service", "subname": "lessive, impression de documents..."]],
                "signals": [["id": "spam", "name": "Spam"]]
            ], "reactions": [Any]()]))

        case ("GET", "neighborhood_images"):
            return (200, Self.json(["neighborhood_images": [["id": 15, "title": "Image 15", "image_url": "https://example.org/groups/15.jpg"]]]))

        case ("GET", "entourage_images"):
            return (200, Self.json(["entourage_images": [["id": 32, "title": "Image 32", "landscape_url": "https://example.org/events/32.jpg",
                                                            "landscape_small_url": "https://example.org/events/32_small.jpg",
                                                            "portrait_url": "https://example.org/events/32_p.jpg",
                                                            "portrait_small_url": "https://example.org/events/32_p_small.jpg"]]]))

        // --- Créations : la réponse reprend ce que l'app a envoyé, avec un identifiant fabriqué
        case ("POST", "neighborhoods"):
            let sent = body["neighborhood"] as? [String: Any] ?? [:]
            let id = takeCreatedId()
            return (201, Self.json(["neighborhood": [
                "id": id, "uuid_v2": "stub-group-\(id)", "name": sent["name"] ?? "", "description": sent["description"] ?? "",
                "interests": sent["interests"] ?? [Any](), "past_outings_count": 0, "future_outings_count": 0,
                "has_ongoing_outing": false, "members_count": 1, "member": true, "members": [Any](),
                "user": ["id": 1, "display_name": "Camille Test"]
            ] as [String: Any]]))

        case ("POST", "outings"):
            let sent = body["outing"] as? [String: Any] ?? [:]
            let id = takeCreatedId()
            return (201, Self.json(["outing": [
                "id": id, "uuid": "stub-event-\(id)", "uuid_v2": "stub-event-\(id)", "status": "open",
                "title": sent["title"] ?? "", "description": sent["description"] ?? "", "online": sent["online"] ?? false
            ] as [String: Any]]))

        case ("POST", "contributions"), ("POST", "solicitations"):
            let key = path == "contributions" ? "contribution" : "solicitation"
            let sent = body[key] as? [String: Any] ?? [:]
            let id = takeCreatedId()
            let action: [String: Any] = [
                "id": id, "uuid": "stub-action-\(id)", "uuid_v2": "stub-action-\(id)", "status": "open",
                "title": sent["title"] ?? "", "description": sent["description"] ?? "", "section": sent["section"] ?? "",
                "author": ["id": 1, "display_name": "Camille Test"],
                // Comme le vrai serveur : date de création et lieu, sinon le détail affiche « Créé - par »
                // et une carte de France sans épingle.
                "created_at": Self.apiDateString(Date()),
                "location": sent["location"] ?? ["latitude": 48.8566, "longitude": 2.3522],
                "metadata": ["city": "Paris", "display_address": "Paris (75004)"]
            ]
            remember(action, at: "\(path)/\(id)")
            return (201, Self.json([key: action]))

        case ("GET", _) where storedCreatedObject(at: path) != nil:
            let key = path.hasPrefix("contributions") ? "contribution" : path.hasPrefix("solicitations") ? "solicitation" : path.hasPrefix("outings") ? "outing" : "neighborhood"
            return (200, Self.json([key: storedCreatedObject(at: path) as Any]))

        // --- Conversation : une discussion privée avec un message reçu, puis ceux que l'utilisateur envoie
        case ("GET", "conversations/memberships"):
            // Pagination réaliste : seule la première page contient la conversation.
            if Self.page(of: request) > 1 { return (200, Self.json(["memberships": [Any]()])) }
            lock.lock(); let last = storedConversationMessages.first; lock.unlock()
            return (200, Self.json(["memberships": [[
                "status": "accepted", "joinable_status": "accepted", "name": "Jean M.", "subname": "",
                "joinable_type": "conversation", "joinable_id": Self.conversationId, "number_of_people": 2,
                "number_of_root_chat_messages": 1, "number_of_unread_messages": 0,
                "last_chat_message": last?["content"] ?? "", "last_chat_message_datetime": "2026-05-01T09:15:00.000+0000"
            ] as [String: Any]]]))

        case ("GET", "conversations"):
            return (200, Self.json(["conversations": [conversationJSON()]]))

        case ("GET", "conversations/\(Self.conversationId)"), ("GET", "conversations/uitest-outing-701"):
            // La seconde route sert « showDiscussion » de la page d'un événement (uuid_v2 de l'événement 701).
            return (200, Self.json(["conversation": conversationJSON()]))

        case ("GET", "conversations/\(Self.conversationId)/chat_messages"):
            lock.lock(); let messages = storedConversationMessages; lock.unlock()
            return (200, Self.json(["chat_messages": messages]))

        case ("POST", "conversations/\(Self.conversationId)/chat_messages"):
            let sent = body["chat_message"] as? [String: Any] ?? [:]
            let message: [String: Any] = [
                "id": takeCreatedId(), "content": sent["content"] ?? "", "content_html": sent["content"] ?? "",
                "created_at": "2026-05-01T09:20:00.000+0000", "message_type": "text", "has_comments": false,
                "user": ["id": 1, "display_name": "Camille Test"]
            ]
            lock.lock(); storedConversationMessages.insert(message, at: 0); lock.unlock()
            return (201, Self.json(["chat_message": message]))

        default:
            // Toute autre route de l'app (notifs, groupes, ressources…) répond vide pour ne rien casser.
            return (200, Self.json([String: Any]()))
        }
    }


    // MARK: - Listes longues (pagination)

    /// Nombre d'éléments de plus qu'une page entière : la page 1 est pleine (`per` éléments), la page 2 n'en a que
    /// `extraItemsOnLastPage`, la page 3 est vide. Ainsi l'app ne peut atteindre la page 2 qu'en défilant.
    static let extraItemsOnLastPage = 3

    /// Réponse paginée des listes d'onglets quand `listsScenario == .many`, ou `nil` si la route n'en fait pas partie.
    /// Les identifiants sont disjoints entre listes (groupes 5000+, événements 6000+, mes événements 6500+, demandes
    /// 7000+, contributions 7500+) pour que les tests reconnaissent d'où vient une cellule.
    private func pagedList(for path: String, request: URLRequest) -> [String: Any]? {
        let items = request.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?.queryItems ?? []
        let page = max(items.first { $0.name == "page" }?.value.flatMap(Int.init) ?? 1, 1)
        let per = max(items.first { $0.name == "per" }?.value.flatMap(Int.init) ?? 10, 1)
        let total = per + Self.extraItemsOnLastPage
        let indices = ((page - 1) * per ..< min(page * per, total))

        switch path {
        case "neighborhoods":
            return ["neighborhoods": indices.map { Self.fakeGroup(id: 5000 + $0) }]
        case "outings":
            return ["outings": indices.map { Self.fakeListOuting(id: 6000 + $0) }]
        case _ where path.hasPrefix("users/") && path.hasSuffix("/outings"):
            return ["outings": indices.map { Self.fakeListOuting(id: 6500 + $0) }]
        case "solicitations":
            return ["solicitations": indices.map { Self.fakeAction(id: 7000 + $0, title: "Demande") }]
        case "contributions":
            return ["contributions": indices.map { Self.fakeAction(id: 7500 + $0, title: "Contribution") }]
        default:
            return nil
        }
    }

    static func fakeGroup(id: Int) -> [String: Any] {
        ["id": id, "uuid_v2": "uitest-group-\(id)", "name": "Groupe \(id)", "description": "Groupe de test \(id)",
         "interests": [Any](), "past_outings_count": 0, "future_outings_count": 0, "has_ongoing_outing": false,
         "members_count": 4, "member": false, "members": [Any](), "user": ["id": 2, "display_name": "Alex Test"]]
    }

    /// Détail d'un événement vu par l'utilisateur 1 (Camille Test) : organisateur (auteur = 1), inscrit ou simple visiteur.
    static func fakeEventDetail(id: Int, role: String, variant: String = "") -> [String: Any] {
        let isOrganizer = role == "organizer"
        let isMember = role == "member" || isOrganizer
        var metadata: [String: Any] = ["starts_at": "2030-06-15T14:00:00.000+0000", "ends_at": "2030-06-15T16:00:00.000+0000",
                                       "display_address": "12 rue des Lilas, 75011 Paris", "place_limit": 20]
        if variant == "past" {
            metadata["starts_at"] = "2020-06-15T14:00:00.000+0000"
            metadata["ends_at"] = "2020-06-15T16:00:00.000+0000"
        }
        var detail: [String: Any] = [
            "id": id, "uuid": "uitest-outing-\(id)", "uuid_v2": "uitest-outing-\(id)", "status": "open",
            "title": "Café partagé du 11e", "description": "Un café pour se rencontrer, sans rien à préparer.",
            "online": false, "members_count": variant == "full" ? 20 : 4, "member": isMember,
            // Participants sans photo : la ligne « 4 participants » affiche leurs initiales (EN-9906).
            "members": [["id": 11, "display_name": "Alice M."], ["id": 12, "display_name": "Bob Durand"]],
            "interests": ["cuisine"],
            "author": ["id": isOrganizer ? 1 : 2, "display_name": isOrganizer ? "Camille T." : "Alex T."],
            "location": ["latitude": 48.8566, "longitude": 2.3522],
            "metadata": metadata]
        if variant == "no_author" { detail.removeValue(forKey: "author") }
        if variant == "unlimited" {
            metadata.removeValue(forKey: "place_limit")
            detail["metadata"] = metadata
        }
        return detail
    }

    static func fakeListOuting(id: Int) -> [String: Any] {
        ["id": id, "uuid": "uitest-outing-\(id)", "uuid_v2": "uitest-outing-\(id)", "status": "open",
         "title": "Événement \(id)", "online": false, "members_count": 3,
         "metadata": ["starts_at": "2026-12-20T10:00:00.000+0000", "display_address": "Paris"]]
    }

    static func fakeAction(id: Int, title: String) -> [String: Any] {
        ["id": id, "uuid": "uitest-action-\(id)", "uuid_v2": "uitest-action-\(id)", "status": "open",
         "title": "\(title) \(id)", "description": "\(title) de test \(id)", "section": "services",
         "author": ["id": 2, "display_name": "Alex Test"], "created_at": apiDateString(Date()),
         "location": ["latitude": 48.8566, "longitude": 2.3522],
         "metadata": ["city": "Paris", "display_address": "Paris (75004)"]]
    }

    // MARK: - Liste d'événements (écran de fin d'onboarding)

    /// Trois événements (deux en présentiel, un en ligne) sur la page 1 uniquement. Avec `zone_only`, ils ne sortent
    /// que si la requête ne filtre pas par centres d'intérêt (`interest_list`).
    private func outings(for request: URLRequest) -> [[String: Any]] {
        let items = request.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?.queryItems ?? []
        let page = items.first { $0.name == "page" }?.value.flatMap(Int.init) ?? 1
        let filtered = !(items.first { $0.name == "interest_list" }?.value ?? "").isEmpty
        if outingsScenario == .zoneMany {
            guard page == 1, !filtered else { return [] }
            return Self.fakeZoneOutings
        }
        if outingsScenario == .many {
            switch page {
            case 1: return Self.fakeOutings(ids: 811...820)
            case 2: return Self.fakeOutings(ids: 821...822)
            default: return []
            }
        }
        guard page == 1 else { return [] }
        switch outingsScenario {
        case .none, .many, .zoneMany: return []
        case .zoneOnly where filtered: return []
        case .interests, .zoneOnly: return Self.fakeOutings
        }
    }

    static let fakeOutings: [[String: Any]] = [
        (801, "Café partagé du 11e", false, "2026-12-05T14:00:00.000+0000"),
        (802, "Atelier cuisine en ligne", true, "2026-12-06T18:30:00.000+0000"),
        (803, "Balade au parc", false, "2026-12-07T10:00:00.000+0000")
    ].map { (id, title, online, start) -> [String: Any] in
        ["id": id, "uuid": "uitest-outing-\(id)", "uuid_v2": "uitest-outing-\(id)", "status": "open",
         "title": title, "online": online, "metadata": ["starts_at": start]]
    }

    /// Scénario `zone_many` : 8 événements aux dates mélangées. Les 5 plus proches : 834, 832, 836, 837, 838 (dans cet ordre).
    static let fakeZoneOutings: [[String: Any]] = [
        (831, "2026-12-20"), (832, "2026-12-09"), (833, "2026-12-18"), (834, "2026-12-08"),
        (835, "2026-12-25"), (836, "2026-12-10"), (837, "2026-12-11"), (838, "2026-12-12")
    ].map { (id, day) -> [String: Any] in
        ["id": id, "uuid": "uitest-outing-\(id)", "uuid_v2": "uitest-outing-\(id)", "status": "open",
         "title": "Événement \(id)", "online": false, "metadata": ["starts_at": "\(day)T10:00:00.000+0000"]]
    }

    /// Événements en présentiel, un par identifiant (scénario `many`).
    static func fakeOutings(ids: ClosedRange<Int>) -> [[String: Any]] {
        ids.map { id in
            ["id": id, "uuid": "uitest-outing-\(id)", "uuid_v2": "uitest-outing-\(id)", "status": "open",
             "title": "Événement \(id)", "online": false, "metadata": ["starts_at": "2026-12-08T10:00:00.000+0000"]]
        }
    }

    private static func queryInt(_ name: String, in request: URLRequest) -> Int? {
        request.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?.queryItems?
            .first { $0.name == name }?.value.flatMap(Int.init)
    }

    private static func queryWithoutToken(of url: URL?) -> String {
        (url?.query ?? "").split(separator: "&").filter { !$0.hasPrefix("token=") }.joined(separator: "&")
    }

    // MARK: - Moteur « Votre prochain pas »

    /// Les deux prochains pas successifs du faux moteur : l'identifiant est celui du `next_step`, la cible celui de l'objet.
    private static func nextStepJSON(id: Int, kind: String, targetId: Int, title: String, extra: [String: Any] = [:]) -> [String: Any] {
        var target: [String: Any] = ["id": targetId, "title": title, "online": true,
                                     "metadata": ["starts_at": "2026-12-05T14:00:00.000Z", "display_address": NSNull()]]
        target.merge(extra) { _, new in new }
        return ["id": id, "kind": kind, "placement": "hero", "target": target,
                "reasons": [["code": "near_you", "text": "C'est près de chez vous."],
                            ["code": "shared_interests", "text": "Vous aimez les rencontres."]]]
    }

    static let firstNextStepId = 11
    static let secondNextStepId = 12
    static let firstNextStepTitle = "Café solidaire du 11e"
    static let secondNextStepTitle = "Papotage du jeudi"
    /// Identifiants des cibles des autres pistes : la ligne est `suggestion_explorer_others-outing-<id>`.
    static let otherOutingId = 701
    static let otherGroupId = 702

    private func currentNextStep() -> [String: Any]? {
        lock.lock(); let ignored = ignoredNextStepIds; lock.unlock()
        switch nextStepScenario {
        case .none, .explorerOnly: return nil
        case .full, .ignoreWithoutNext:
            if !ignored.contains(Self.firstNextStepId) {
                return Self.nextStepJSON(id: Self.firstNextStepId, kind: "outing", targetId: 501, title: Self.firstNextStepTitle)
            }
            if !ignored.contains(Self.secondNextStepId) {
                return Self.nextStepJSON(id: Self.secondNextStepId, kind: "outing", targetId: 502, title: Self.secondNextStepTitle)
            }
            return nil
        }
    }

    private func nextNextStep(afterIgnoring id: Int) -> [String: Any]? {
        id == Self.firstNextStepId
            ? Self.nextStepJSON(id: Self.secondNextStepId, kind: "outing", targetId: 502, title: Self.secondNextStepTitle)
            : nil
    }

    private func othersNextSteps() -> [[String: Any]] {
        switch nextStepScenario {
        case .none: return []
        case .full, .explorerOnly, .ignoreWithoutNext:
            return [
                ["kind": "outing", "placement": "others",
                 "target": ["id": Self.otherOutingId, "title": "Atelier cuisine partagé", "online": false,
                            "metadata": ["starts_at": "2026-12-06T10:00:00.000Z", "display_address": "Paris 11e"]]],
                ["kind": "neighborhood", "placement": "others",
                 "target": ["id": Self.otherGroupId, "name": "Voisins du quartier", "national": true, "description": "Un groupe d'entraide"]]
            ]
        }
    }

    // MARK: - Conversation de test

    private static let conversationId = 301

    /// Même format que les dates du serveur (« 2026-05-01T09:15:00.000+0000 »).
    private static func apiDateString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSZ"
        return formatter.string(from: date)
    }

    private static let firstConversationMessage: [String: Any] = [
        "id": 8000, "content": "Bonjour, comment ça va ?", "content_html": "Bonjour, comment ça va ?",
        "created_at": "2026-05-01T09:15:00.000+0000", "message_type": "text", "has_comments": false,
        "user": ["id": 3, "display_name": "Jean M."]
    ]

    private func remember(_ object: [String: Any], at path: String) {
        lock.lock(); storedCreated[path] = object; lock.unlock()
    }

    private func storedCreatedObject(at path: String) -> [String: Any]? {
        lock.lock(); defer { lock.unlock() }
        return storedCreated[path]
    }

    private func takeCreatedId() -> Int {
        lock.lock(); defer { lock.unlock() }
        nextCreatedId += 1
        return nextCreatedId
    }

    private func conversationJSON() -> [String: Any] {
        lock.lock(); let last = storedConversationMessages.first; lock.unlock()
        return [
            "id": Self.conversationId, "uuid": "1_list_me_with_3", "uuid_v2": "1_list_me_with_3", "type": "private", "name": "Jean M.",
            "number_of_unread_messages": 0, "section": "social", "has_personal_post": true, "member": true, "members_count": 2,
            "creator": true,
            "last_message": ["text": last?["content"] ?? "", "date": "2026-05-01T09:15:00.000+0000"],
            "user": ["id": 3, "display_name": "Jean M."],
            "author": ["id": 3, "display_name": "Jean M."],
            "members": [["id": 3, "display_name": "Jean M."], ["id": 1, "display_name": "Camille Test"]]
        ]
    }

    private func addEvent(_ event: String) {
        lock.lock(); defer { lock.unlock() }
        if !storedEvents.contains(event) { storedEvents.append(event) }
    }

    /// Événement de suivi (Firebase) reçu par la couture `AnalyticsLoggerManager.eventSink` : journalisé comme une
    /// requête `ANALYTICS <nom>` pour que les tests vérifient qu'un écran ou une action est bien mesuré.
    func recordAnalytics(name: String) {
        record(RecordedRequest(method: "ANALYTICS", path: name, body: [:]))
    }

    private func record(_ request: RecordedRequest) {
        lock.lock()
        storedRequests.append(request)
        let url = requestLogURL
        lock.unlock()

        guard let url = url else { return }
        let line: [String: Any] = ["method": request.method, "path": request.path, "body": request.body, "query": request.query]
        guard var data = try? JSONSerialization.data(withJSONObject: line, options: [.sortedKeys]) else { return }
        data.append(0x0A)
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(data)
            try? handle.close()
        } else {
            try? data.write(to: url)
        }
    }

    private static func page(of request: URLRequest) -> Int {
        guard let url = request.url, let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return 1 }
        return components.queryItems?.first { $0.name == "page" }?.value.flatMap(Int.init) ?? 1
    }

    private static func normalizedPath(of url: URL?) -> String {
        guard let path = url?.path else { return "" }
        let trimmed = path.components(separatedBy: "/api/v1/").last ?? path
        return trimmed.hasPrefix("/") ? String(trimmed.dropFirst()) : trimmed
    }

    private static func readBody(of request: URLRequest) -> [String: Any] {
        var data = request.httpBody
        if data == nil, let stream = request.httpBodyStream {
            stream.open()
            defer { stream.close() }
            var collected = Data()
            var buffer = [UInt8](repeating: 0, count: 1024)
            while stream.hasBytesAvailable {
                let count = stream.read(&buffer, maxLength: buffer.count)
                if count <= 0 { break }
                collected.append(buffer, count: count)
            }
            data = collected
        }
        guard let data = data, !data.isEmpty,
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        return object
    }
}

/// Réponses du faux moteur « Votre prochain pas » (`UITEST_SUGGESTIONS`).
enum NextStepScenario: String {
    /// Aucune suggestion (défaut des tests d'interface).
    case none
    /// Un prochain pas, deux autres pistes ; `ignore` renvoie le suivant.
    case full
    /// Pas de prochain pas : la zone Autres seule.
    case explorerOnly = "explorer_only"
    /// `ignore` ne renvoie pas de suivante : l'app relit `GET next_steps/current`.
    case ignoreWithoutNext = "ignore_without_next"

    var ignoreReturnsNext: Bool { self == .full }
}

/// Réponses des listes d'onglets (`UITEST_LISTS`).
enum ListsScenario: String {
    /// Listes vides (comportement par défaut du faux backend).
    case none
    /// Chaque liste renvoie une page pleine (`per` éléments), puis `StubBackend.extraItemsOnLastPage` éléments, puis rien.
    case many
}

/// Réponses de `GET outings` (`UITEST_OUTINGS`).
enum OutingsScenario: String {
    /// Aucun événement dans la zone.
    case none
    /// Des événements, avec ou sans filtre d'intérêts.
    case interests
    /// Des événements seulement sans filtre d'intérêts (les centres d'intérêt choisis ne donnent rien).
    case zoneOnly = "zone_only"
    /// Plus d'une page : 10 événements sur la page 1 (811 à 820), 2 sur la page 2 (821 et 822), rien ensuite.
    case many
    /// Aucun événement avec les intérêts, 8 événements dans la zone, dates mélangées (831 à 838) : le repli n'en garde que les 5 plus proches.
    case zoneMany = "zone_many"
}

/// `URLProtocol` qui redirige tout vers `StubBackend`. À installer via `NetworkManager.setProtocolClasses`.
final class StubURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        // La requête est enregistrée tout de suite ; seule la réponse peut être retardée.
        let result = StubBackend.shared.handle(request)
        let isSkip = request.httpMethod == "POST" && request.url?.path.hasSuffix("users/onboarding_step_skipped") == true
        let delay = isSkip ? StubBackend.shared.skipResponseDelay : 0

        let respond = { [self] in
            guard let url = request.url,
                  let response = HTTPURLResponse(url: url, statusCode: result.status, httpVersion: "HTTP/1.1",
                                                 headerFields: ["Content-Type": "application/json"]) else {
                client?.urlProtocol(self, didFailWithError: URLError(.badURL))
                return
            }
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: result.data)
            client?.urlProtocolDidFinishLoading(self)
        }

        if delay > 0 {
            DispatchQueue.global().asyncAfter(deadline: .now() + delay, execute: respond)
        } else {
            respond()
        }
    }

    override func stopLoading() {}
}
#endif
