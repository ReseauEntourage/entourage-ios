#if DEBUG
import Foundation
import UIKit
import SimpleKeychain
import FirebaseCore
#if canImport(FirebaseInAppMessaging)
import FirebaseInAppMessaging
#endif

/// Prépare l'app pour les tests UI (XCUITest) quand elle est lancée avec l'argument `-UITestMode`.
///
/// - branche `NetworkManager` sur `StubBackend` (aucun appel réseau réel)
/// - crée un faux utilisateur connecté pour passer directement sur l'accueil
/// - charge les fake data du `home/summary` depuis `UITEST_EVENTS` (events séparés par des virgules)
/// - écrit chaque requête dans le fichier `UITEST_REQUEST_LOG` pour que le test les vérifie
enum UITestBootstrap {
    static let launchArgument = "-UITestMode"
    static let eventsEnvKey = "UITEST_EVENTS"
    static let requestLogEnvKey = "UITEST_REQUEST_LOG"
    /// Simule une dernière connexion il y a N jours (règle J14 du parcours de bienvenue).
    static let lastConnectionDaysAgoEnvKey = "UITEST_LAST_CONNECTION_DAYS_AGO"
    /// Simule un compte créé il y a N jours (règle J30 du parcours de bienvenue).
    static let accountAgeDaysEnvKey = "UITEST_ACCOUNT_AGE_DAYS"
    /// Retarde la réponse du skip de N millisecondes (serveur lent).
    static let skipDelayMsEnvKey = "UITEST_SKIP_DELAY_MS"

    /// Événements de `GET outings` : `none` (défaut), `interests` ou `zone_only` (voir `OutingsScenario`).
    static let outingsEnvKey = "UITEST_OUTINGS"
    /// Listes des onglets (groupes, événements, entraide) : `none` (défaut) ou `many` (voir `ListsScenario`).
    static let listsEnvKey = "UITEST_LISTS"
    /// Contenus pédagogiques de l'accueil : nombre de contenus non lus (un contenu déjà lu les précède). Absent : aucun.
    static let pedagosEnvKey = "UITEST_PEDAGOS"
    /// Section « Événements à venir » de la home : voir `StubBackend.registeredOutings`.
    static let registeredEventsEnvKey = "UITEST_REGISTERED_EVENTS"
    static let nearbyEventsEnvKey = "UITEST_NEARBY_EVENTS"
    static let nearbyFailsEnvKey = "UITEST_NEARBY_FAILS"
    static let guideEnvKey = "UITEST_GUIDE"
    /// Rôle de l'utilisateur sur l'événement 701 : `visitor` (défaut), `member` ou `organizer`.
    static let eventRoleEnvKey = "UITEST_EVENT_ROLE"
    /// Le message de bienvenue d'après l'inscription échoue (`1`).
    static let eventChatFailsEnvKey = "UITEST_EVENT_CHAT_FAILS"
    /// Variante de l'événement 701 : `no_author`, `past`, `full`, `load_fails` (voir `StubBackend.eventVariant`).
    static let eventVariantEnvKey = "UITEST_EVENT_VARIANT"
    static let eventJoinFailsEnvKey = "UITEST_EVENT_JOIN_FAILS"
    static let conversationFailsEnvKey = "UITEST_CONVERSATION_FAILS"
    /// Contact Entourage dans le résumé d'accueil (`1`) ; absent par défaut.
    static let moderatorEnvKey = "UITEST_MODERATOR"
    /// Prénom et genre (`female` / `male`) du faux utilisateur ; sans prénom, le gabarit « sans prénom » s'applique.
    static let userFirstNameEnvKey = "UITEST_USER_FIRSTNAME"
    static let userGenderEnvKey = "UITEST_USER_GENDER"
    /// Lien universel ouvert une fois l'accueil affiché (couture de test des liens profonds).
    static let openURLEnvKey = "UITEST_OPEN_URL"
    /// Démarre directement dans l'onboarding amélioré : `intro` (écran d'accueil) ou `end` (écran de fin).
    static let onboardingEnvKey = "UITEST_ONBOARDING"
    /// Profil de l'inscrit : `riverain` (défaut), `precaire` (`preference == "contribution"`), `isolated` (goal ask_for_help),
    /// `association` (parcours Association : involvements d'abord, puis intérêts, puis présentation).
    static let onboardingProfileEnvKey = "UITEST_ONBOARDING_PROFILE"
    /// Pour `end` : involvements choisis (séparés par des virgules) et centres d'intérêt de l'inscrit.
    static let onboardingInvolvementsEnvKey = "UITEST_ONBOARDING_INVOLVEMENTS"
    static let onboardingInterestsEnvKey = "UITEST_ONBOARDING_INTERESTS"

    /// Active le vrai fournisseur « Votre prochain pas » (sinon aucune suggestion) ; le scénario du faux moteur
    /// est lu dans `UITEST_SUGGESTIONS` (`NextStepScenario`, `full` par défaut).
    static let suggestionsLaunchArgument = "-UITestSuggestions"
    static let suggestionsScenarioEnvKey = "UITEST_SUGGESTIONS"

    static var usesSuggestionEngine: Bool {
        ProcessInfo.processInfo.arguments.contains(suggestionsLaunchArgument)
    }

    static var isActive: Bool {
        ProcessInfo.processInfo.arguments.contains(launchArgument)
    }

    /// À appeler dans `didFinishLaunching`, après `FirebaseApp.configure`.
    /// Firebase In-App Messaging n'est pas branché sur le `StubBackend` : il récupère les campagnes du vrai projet
    /// Firebase (ex. la campagne « Test iOS ») et affiche sa modale par-dessus l'app à un moment imprévisible,
    /// ce qui bloque les taps des tests UI. On en coupe l'affichage pendant les tests.
    static func configureFirebaseIfNeeded() {
        guard isActive, FirebaseApp.app() != nil else { return }
        #if canImport(FirebaseInAppMessaging)
        InAppMessaging.inAppMessaging().messageDisplaySuppressed = true
        #endif
    }

    /// À appeler dans `didFinishLaunching`, une fois l'environnement initialisé.
    static func configureIfNeeded() {
        guard isActive else { return }
        let env = ProcessInfo.processInfo.environment

        if let logPath = env[requestLogEnvKey], !logPath.isEmpty {
            StubBackend.shared.requestLogURL = URL(fileURLWithPath: logPath)
        }
        let events = (env[eventsEnvKey] ?? "")
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        StubBackend.shared.reset(events: events)
        StubBackend.shared.skipResponseDelay = (Double(env[skipDelayMsEnvKey] ?? "") ?? 0) / 1000
        StubBackend.shared.nextStepScenario = usesSuggestionEngine
            ? (NextStepScenario(rawValue: env[suggestionsScenarioEnvKey] ?? "") ?? .full) : .none
        StubBackend.shared.outingsScenario = OutingsScenario(rawValue: env[outingsEnvKey] ?? "") ?? .none
        StubBackend.shared.pedagoUnreadCount = Int(env[pedagosEnvKey] ?? "")
        func jsonList(_ key: String) -> [[String: Any]]? {
            env[key].flatMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? [[String: Any]] }
        }
        StubBackend.shared.registeredOutings = jsonList(registeredEventsEnvKey)
        StubBackend.shared.nearbyOutings = jsonList(nearbyEventsEnvKey)
        StubBackend.shared.failsNearbyOutings = env[nearbyFailsEnvKey] == "1"
        StubBackend.shared.includesCreateEventGuide = env[guideEnvKey] == "1"
        StubBackend.shared.eventDetailRole = env[eventRoleEnvKey] ?? "visitor"
        if env["UITEST_JOURNEY_HIDDEN"] == "1" { StubBackend.shared.presetJourneyHidden() }
        StubBackend.shared.failsEventChatMessage = env[eventChatFailsEnvKey] == "1"
        StubBackend.shared.eventVariant = env[eventVariantEnvKey] ?? ""
        StubBackend.shared.failsEventJoin = env[eventJoinFailsEnvKey] == "1"
        StubBackend.shared.failsConversationCreate = env[conversationFailsEnvKey] == "1"
        StubBackend.shared.hasModerator = env[moderatorEnvKey] == "1"
        // Les événements de suivi vont au journal des requêtes (`ANALYTICS <nom>`) au lieu de Firebase.
        AnalyticsLoggerManager.eventSink = { name, _ in StubBackend.shared.recordAnalytics(name: name) }
        StubBackend.shared.listsScenario = ListsScenario(rawValue: env[listsEnvKey] ?? "") ?? .none
        NetworkManager.sharedInstance.setProtocolClasses([StubURLProtocol.self])

        // Faux utilisateur connecté + état propre du parcours de bienvenue.
        var user = User()
        user.sid = 1
        user.uuid = "uitest-uuid" // requis par la chaîne de chargement de l'accueil (getMyGroups…)
        user.token = "uitest-token"
        user.firebaseProperties = [:]
        let onboardingProfile = env[onboardingEnvKey] == nil ? nil : (env[onboardingProfileEnvKey] ?? "riverain")
        if onboardingProfile == "isolated" { user.goal = "ask_for_help" }

        // `created_at` est une propriété privée du modèle : on passe par un aller-retour JSON
        // (à partir d'un utilisateur complet, le décodage exigeant toutes les clés non optionnelles).
        if let ageDays = Int(env[accountAgeDaysEnvKey] ?? ""),
           let data = try? JSONEncoder().encode(user),
           var json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = TimeZone(abbreviation: "UTC")
            formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSXXX"
            json["created_at"] = formatter.string(from: Date().addingTimeInterval(-Double(ageDays) * 86_400))
            if let patched = try? JSONSerialization.data(withJSONObject: json),
               let decoded = try? JSONDecoder().decode(User.self, from: patched) {
                user = decoded
            }
        }
        if let firstName = env[userFirstNameEnvKey] { user.firstname = firstName }
        if let gender = env[userGenderEnvKey] { user.gender = gender }
        UserDefaults.currentUser = user

        if let daysAgo = Int(env[lastConnectionDaysAgoEnvKey] ?? "") {
            WelcomeJourneyAutoSkip.recordConnection(at: Date().addingTimeInterval(-Double(daysAgo) * 86_400 - 60))
        } else {
            UserDefaults.standard.removeObject(forKey: WelcomeJourneyAutoSkip.lastConnectionKey)
        }
        A0SimpleKeychain().setString("uitest", forKey: kKeychainPassword)
        // « Masquer le parcours » mémorise le masquage par utilisateur : sans ce reset, le scénario qui le masque
        // cache le parcours pour tous les lancements suivants (même faux utilisateur) sur ce simulateur.
        WelcomeJourneyHiddenFlag.clear(userId: user.uuid)
        // Reset au lancement (déterminisme des tests) : la clé est par utilisateur et survit à la déconnexion en réel.
        // Exception : `-UITestKeepCelebrationFlag` simule une relance de l'app avec la fenêtre déjà vue.
        if !ProcessInfo.processInfo.arguments.contains("-UITestKeepCelebrationFlag") {
            WelcomeCelebrationFlag.clear(userId: user.uuid)
        }
        if env["UITEST_CELEBRATION_SEEN"] == "1" { WelcomeCelebrationFlag.markShown(userId: user.uuid) }
        UserDefaults.standard.removeObject(forKey: "hasShownWelcomeNationalGroupSnackbar")

        if let profile = onboardingProfile { prepareOnboarding(profile: profile, env: env) }

        if let link = env[openURLEnvKey], let components = URLComponents(string: link) {
            openLinkOnceHomeIsShown(components, attemptsLeft: 120)
        }
    }

    /// Ouvre un lien universel comme le ferait le système, mais seulement quand la barre d'onglets est affichée.
    private static func openLinkOnceHomeIsShown(_ components: URLComponents, attemptsLeft: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let root = UIApplication.shared.windows.first(where: { $0.isKeyWindow })?.rootViewController
            if containsTabBar(root) || attemptsLeft <= 0 {
                UniversalLinkManager.handleUniversalLink(components: components)
            } else {
                openLinkOnceHomeIsShown(components, attemptsLeft: attemptsLeft - 1)
            }
        }
    }

    private static func containsTabBar(_ controller: UIViewController?) -> Bool {
        guard let controller = controller else { return false }
        if controller is UITabBarController { return true }
        return controller.children.contains { containsTabBar($0) } || containsTabBar(controller.presentedViewController)
    }

    private static func prepareOnboarding(profile: String, env: [String: String]) {
        let config = EnhancedOnboardingConfiguration.shared
        config.preference = profile == "precaire" ? "contribution" : ""
        config.numberOfFilterForEvent = []
        if env[onboardingEnvKey] == "end" {
            let list = { (key: String) in (env[key] ?? "").split(separator: ",").map(String.init) }
            OnboardingEndChoicesManager.shared.updateChoices(interests: list(onboardingInterestsEnvKey), concerns: nil,
                                                             involvements: list(onboardingInvolvementsEnvKey))
            config.numberOfFilterForEvent = Set(list(onboardingInterestsEnvKey))
        }
    }

    /// Écran affiché à la place de l'accueil quand `UITEST_ONBOARDING` est renseigné (à poser comme racine de la fenêtre).
    static func onboardingRootViewController() -> UIViewController? {
        guard isActive, let start = ProcessInfo.processInfo.environment[onboardingEnvKey] else { return nil }
        let storyboard = UIStoryboard(name: "EnhancedOnboarding", bundle: nil)
        let identifier = start == "end" ? "enhancedOnboardingEnd" : "enhancedOnboardingIntro"
        let controller = storyboard.instantiateViewController(withIdentifier: identifier)
        if let intro = controller as? EnhancedOnboardingIntro {
            intro.isAssociationGoal = ProcessInfo.processInfo.environment[onboardingProfileEnvKey] == "association"
        }
        return controller
    }
}
#endif
