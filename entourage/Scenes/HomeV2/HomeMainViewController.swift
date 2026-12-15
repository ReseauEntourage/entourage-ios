//
//  HomeMainViewController.swift
//  entourage
//
//  Created by Clement entourage on 20/09/2023.
//

import Foundation
import UIKit
import SafariServices
import SVProgressHUD
import CoreLocation
import GooglePlaces
import FirebaseMessaging
import SwiftUI

enum seeAllCellType {
    case seeAllDemand
    case seeAllEvent
    case seeAllGroup
    case seeAllPedago
}

enum HomeV2DTO {
    case cellTitle(title: String, subtitle: String)
    /// Titre de section avec un lien « Voir tout » à droite (EN-9940).
    case cellTitleSeeAll(title: String, seeAllType: seeAllCellType)
    case cellAction(actions: [Action])
    case cellSeeAll(seeAllType: seeAllCellType)
    case cellEvent(events: [Event])
    case cellGroup(groups: [Neighborhood])
    case cellPedago(pedago: PedagogicResource)
    case cellMap
    case cellIAmLost(helpType: HomeNeedHelpType)
    case cellInitialPedago(pedagos: [PedagogicResource])
    case cellWelcomeJourney(viewModel: WelcomeJourneyViewModel)
    case cellSolidarityTools
    case cellDonation
    case cellSuggestionHero(card: SuggestionCard?)
    case cellSuggestionExplorer(accesses: [ExplorerAccess]?)
    case cellUpcomingEvents(items: [HomeUpcomingEventItem])
}

class HomeMainViewController: UIViewController, UIPopoverPresentationControllerDelegate {
    
    // OUTLET
    @IBOutlet weak var ui_drivable_top_constraint: NSLayoutConstraint!
    @IBOutlet weak var ui_drivable_table_view_top_constraint: NSLayoutConstraint!
    @IBOutlet weak var ui_table_view: UITableView!
    @IBOutlet weak var ui_button_notif: UIButton!
    @IBOutlet weak var ui_view_notif: UIView!
    @IBOutlet weak var ui_image_notif: UIImageView!
    @IBOutlet weak var ui_image_user_avatar: UIImageView!
    @IBOutlet weak var ui_label_subtitle: UILabel!
    @IBOutlet weak var ui_logo_entourage: UIImageView!
    
    // VARIABLE
    var tableDTO = [HomeV2DTO]()
    var notificationCount = 0
    var allGroups = [Neighborhood]()
    var allEvents = [Event]()
    var allDemands = [Action]()
    var allPedagos = [PedagogicResource]()
    var initialPedagos = [PedagogicResource]()
    let suggestionCoordinator = SuggestionCoordinator()
    var suggestionInsertIndex: Int?
    /// Section « Événements à venir » (EN-9939) : événements où le membre est inscrit (`users/me/outings`) et événements
    /// proches (appel de l'onglet Événements). Chaque liste reste `nil` tant que son appel n'a pas abouti ; un appel en
    /// échec garde la dernière liste connue. Tant que rien n'est affichable, la section, titre compris, n'est pas affichée.
    var registeredEvents: [Event]?
    var nearbyEvents: [Event]?
    
    var currentFilter = EventActionLocationFilters()
    var currentLocationFilter = EventActionLocationFilters()
    var currentSectionsFilter: Sections = Sections()
    var userHome: UserHome = UserHome()
    var currentUser: User? = nil

    var pedagoCreateEvent: PedagogicResource?
    var pedagoCreateGroup: PedagogicResource?
    var isContributionPreference = false
    var shouldLaunchEventPopup: Int? = nil
    var shouldTestOnboarding = false
    private var hasRunEntryGating = false
    private var hasEvaluatedWelcomeAutoSkip = false
    /// Masquage du parcours demandé par le membre, appliqué sans attendre la réponse du backend.
    private var isWelcomeJourneyHiddenOptimistically = false
    /// Le carrousel du parcours était affiché à la dernière construction de la home : sert à détecter sa fin.
    private var welcomeJourneyWasShown = false
    
    var profileViewModel = MyProfileViewModel()

    override func viewDidLoad() {
        super.viewDidLoad()

        SVProgressHUD.show()
        currentUser = UserDefaults.currentUser
        AnalyticsLoggerManager.logEvent(name: View__Home)
        if EnhancedOnboardingConfiguration.shared.shouldNotDisplayCampain == true {
        } else {
            AnalyticsLoggerManager.logEvent(name: home_activate_firebase_message)
        }

        prepareUINotifAndAvatar()
        ui_table_view.delegate = self
        ui_table_view.dataSource = self
        ui_table_view.backgroundColor = UIColor(named: "white_orange_home")

        ui_table_view.register(UINib(nibName: HomeV2CellTitle.identifier, bundle: nil), forCellReuseIdentifier: HomeV2CellTitle.identifier)
        ui_table_view.register(UINib(nibName: HomeSeeAllCell.identifier, bundle: nil), forCellReuseIdentifier: HomeSeeAllCell.identifier)
        ui_table_view.register(UINib(nibName: HomeCellMapButton.identifier, bundle: nil), forCellReuseIdentifier: HomeCellMapButton.identifier)
        ui_table_view.register(UINib(nibName: HomeCellAction.identifier, bundle: nil), forCellReuseIdentifier: HomeCellAction.identifier)
        ui_table_view.register(UINib(nibName: HomeActionHorizontalCollectionCell.identifier, bundle: nil), forCellReuseIdentifier: HomeActionHorizontalCollectionCell.identifier)
        ui_table_view.register(UINib(nibName: HomeEventHorizontalCollectionCell.identifier, bundle: nil), forCellReuseIdentifier: HomeEventHorizontalCollectionCell.identifier)
        ui_table_view.register(UINib(nibName: HomeGroupHorizontalCollectionCell.identifier, bundle: nil), forCellReuseIdentifier: HomeGroupHorizontalCollectionCell.identifier)
        ui_table_view.register(UINib(nibName: HomeCellPedago.identifier, bundle: nil), forCellReuseIdentifier: HomeCellPedago.identifier)
        ui_table_view.register(UINib(nibName: HomeNeedHelpCell.identifier, bundle: nil), forCellReuseIdentifier: HomeNeedHelpCell.identifier)
        ui_table_view.register(UINib(nibName: HomeInitialPedagogicHorizontalCell.identifier, bundle: nil), forCellReuseIdentifier: HomeInitialPedagogicHorizontalCell.identifier)
        ui_table_view.register(UINib(nibName: HomeSolidarityToolsCell.identifier, bundle: nil), forCellReuseIdentifier: HomeSolidarityToolsCell.identifier)
        ui_table_view.register(HomeCellDonation.self, forCellReuseIdentifier: HomeCellDonation.identifier)
        ui_table_view.register(HomeWelcomeJourneyCell.self, forCellReuseIdentifier: HomeWelcomeJourneyCell.identifier)
        ui_table_view.register(SuggestionHeroCell.self, forCellReuseIdentifier: SuggestionHeroCell.identifier)
        ui_table_view.register(SuggestionExplorerCell.self, forCellReuseIdentifier: SuggestionExplorerCell.identifier)
        ui_table_view.register(HomeMyEventsCell.self, forCellReuseIdentifier: HomeMyEventsCell.identifier)
        suggestionCoordinator.onStateChanged = { [weak self] in self?.reloadSuggestionRows() }


        self.checkAndCreateCookieIfNotExists()
        
        if let _user = UserDefaults.currentUser {
            UserService.getDetailsForUser(userId: String(_user.sid)) { user, error in
                if error == nil {
                    UserDefaults.currentUser = user
                }
            }
        }
        
        // SECURITE: Gating retiré d'ici pour éviter les présentations modales pendant le layout
        SVProgressHUD.dismiss()

        NotificationCenter.default.addObserver(self, selector: #selector(handleBadgeCtaNotification(_:)), name: NSNotification.Name(kNotificationBadgeCta), object: nil)
    }

    @objc private func handleBadgeCtaNotification(_ notification: Notification) {
        guard let keyRaw = notification.userInfo?[kNotificationBadgeCtaKey] as? String,
              let key = BadgeKey(rawValue: keyRaw) else { return }
        // Dismiss everything above home (profile, badge list, etc.) then navigate
        dismiss(animated: true) { [weak self] in
            self?.performBadgeCta(key)
        }
    }

    private func performBadgeCta(_ key: BadgeKey) {
        switch key {
        case .premierPas:
            presentEnhancedOnboardingIntro()
        case .premierLien:
            tabBarController?.selectedIndex = MainTab.messages.rawValue
        case .tisseurLiens:
            tabBarController?.selectedIndex = MainTab.groups.rawValue
        case .asPapotage:
            let vc = WelcomeEventsListViewController()
            vc.eventType = .papotages
            vc.modalPresentationStyle = .fullScreen
            present(vc, animated: true)
        case .diffuseurLiens:
            let sb = UIStoryboard(name: StoryboardName.eventCreate, bundle: nil)
            if let vc = sb.instantiateViewController(withIdentifier: "eventCreateVCMain") as? EventCreateMainViewController {
                vc.modalPresentationStyle = .fullScreen
                present(vc, animated: true)
            }
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        currentFilter.resetToDefault()
        self.loadMetadatas()
        self.initHome()
        suggestionCoordinator.homeWillAppear()
        suggestionCoordinator.refreshIfNeeded()
        presentMandatoryLanguageChoiceIfNeeded()
        self.checkForUpdates()
        self.ifEventLastDay()
        if let bundleIdentifier = Bundle.main.bundleIdentifier {
            print("Bundle Identifier: \(bundleIdentifier)")
        }
        getUserInfo()
    }
    
    // SECURITE: Gating déplacé ici (quand la Home est stable graphiquement)
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        runHomeEntryGatingIfNeeded()
    }
    
    func showVotePopupIfNeeded() {
        let userDefaults = UserDefaults.standard
        let hasSeenVotePopup = userDefaults.bool(forKey: "hasSeenVotePopup")

        guard !hasSeenVotePopup else {
            return
        }

        userDefaults.set(true, forKey: "hasSeenVotePopup")

        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        if let popupVC = storyboard.instantiateViewController(withIdentifier: "popupbiencommun") as? PopupBienCommunViewController {
            popupVC.delegate = self
            popupVC.modalPresentationStyle = .overCurrentContext
            self.present(popupVC, animated: true, completion: nil)
        }
    }

    func sendDiscussionSmokeTest() {
        let discussionSmokeCount = UserDefaults.standard.integer(forKey: "discussionSmokeCount")
        UserDefaults.standard.set(discussionSmokeCount + 1, forKey: "discussionSmokeCount")
        
        if discussionSmokeCount >= 1 {
            let hasDeniedDiscussion = UserDefaults.standard.bool(forKey: "HasDeniedDiscussion")
            let hasAcceptedDiscussion = UserDefaults.standard.bool(forKey: "HasAcceptedDiscussion")
            
            if !hasDeniedDiscussion && !hasAcceptedDiscussion {
                let sb = UIStoryboard.init(name: StoryboardName.main, bundle: nil)
                if let vc = sb.instantiateViewController(withIdentifier: "DiscussionSmokeTestViewController") as? DiscussionSmokeTestViewController {
                    if let currentVc = AppState.getTopViewController() {
                        currentVc.present(vc, animated: true)
                    }
                }
            }
        }
    }
    
    func handleEnhancedOnboardingReturn() {
        let config = EnhancedOnboardingConfiguration.shared
        if config.shouldSendOnboardingFromNormalWay {
            SVProgressHUD.dismiss()
            self.sendOnboardingIntro()
            return
        }
    
        if config.isFromOnboardingFromNormalWay {
            config.isFromOnboardingFromNormalWay = false
            SVProgressHUD.dismiss()
            print("eho _category : " , OnboardingEndChoicesManager.shared.categoryForButton)
            if let _category = OnboardingEndChoicesManager.shared.categoryForButton {
                if _category.contains("both_action") || _category.contains("no_event") {
                    if let _vc = AppState.getTopViewController() {
                        if let _tabbar = _vc.tabBarController as? MainTabbarViewController {
                            do {
                                let vc = ActionFormContainerViewController()
                                // "both_actions" can mean "give" or "ask" depending on the persona (see EnhancedOnboardingEnd); "no_event" always suggests a contribution.
                                let isContrib = _category.contains("both_action") ? OnboardingEndChoicesManager.shared.isContribForBothActions : true
                                OnboardingEndChoicesManager.shared.categoryForButton = ""
                                OnboardingEndChoicesManager.shared.isContribForBothActions = true
                                vc.modalPresentationStyle = .fullScreen
                                vc.isContrib = isContrib
                                vc.parentController = self
                                // Si une modale de gating (notif, etc.) a pris le slot de présentation
                                // avant que ce retour d'onboarding ne soit traité, la dismiss d'abord :
                                // sinon UIKit ignore silencieusement ce present() (EN-9530).
                                if _tabbar.presentedViewController != nil {
                                    _tabbar.dismiss(animated: false) {
                                        _tabbar.present(vc, animated: true)
                                    }
                                } else {
                                    _tabbar.present(vc, animated: true)
                                }
                            }
                        }
                    }
                } else if _category.contains("event") {
                    // « Voir tous les événements » : la liste complète, sans filtre d'intérêts ni bulle « filtres appliqués »
                    // (EventListMainV2ViewController ne préfiltre que si la catégorie vaut encore « event »).
                    OnboardingEndChoicesManager.shared.categoryForButton = ""
                    DeepLinkManager.showOutingListUniversalLink()
                } else if _category.contains("resources") {
                    OnboardingEndChoicesManager.shared.categoryForButton = ""
                    let urlString = "https://kahoot.it/challenge/45371e80-fe50-4be5-afec-b37e3d50ede2_1733228323615"
                    if let url = URL(string: urlString) {
                        if let _vc = AppState.getTopViewController() {
                            if let _tabbar = _vc.tabBarController as? MainTabbarViewController {
                                WebLinkManager.openUrl(url: url, openInApp: true, presenterViewController: _tabbar)
                            }
                        }
                    } else {
                        print("Invalid URL string")
                    }
                } else if _category.contains("neighborhoods") {
                    OnboardingEndChoicesManager.shared.categoryForButton = ""
                    DeepLinkManager.showWelcomeTwo()
                }
            }
        }
        
        if config.isInterestsFromSetting {
            config.isInterestsFromSetting = false
            SVProgressHUD.dismiss()
            let profileView = MyProfileView(viewModel: self.profileViewModel)
            self.profileViewModel.navigationDelegate = self
            let hc = MyProfileHostingController(rootView: profileView, viewModel: self.profileViewModel)
            hc.modalPresentationStyle = .fullScreen
            self.tabBarController?.present(hc, animated: false)
            return
        }

        if config.isOnboardingFromSetting {
            config.isOnboardingFromSetting = false
            SVProgressHUD.dismiss()
            let profileView = MyProfileView(viewModel: self.profileViewModel)
            self.profileViewModel.navigationDelegate = self
            let hc = MyProfileHostingController(rootView: profileView, viewModel: self.profileViewModel)
            hc.modalPresentationStyle = .fullScreen
            self.tabBarController?.present(hc, animated: false)
            return
        }
    }

    func testEventLastDay() {
        getEventAndLaunchPopup(eventId: "136208")
    }
    
    func ifEventLastDay() {
        if let _eventId = shouldLaunchEventPopup {
            self.getEventAndLaunchPopup(eventId: String(_eventId))
            shouldLaunchEventPopup = nil
        }
    }
    
    func getEventAndLaunchPopup(eventId: String) {
        EventService.getEventWithId(eventId) { event, error in
            if let _event = event {
                self.launchEventLastDayVC(with: _event)
            }
        }
    }
    
    func sendOnboardingIntro() {
        let storyboard = UIStoryboard(name: "EnhancedOnboarding", bundle: nil)
        if let viewController = storyboard.instantiateViewController(withIdentifier: "enhancedOnboardingIntro") as? EnhancedOnboardingIntro {
            let config = EnhancedOnboardingConfiguration.shared
            if isContributionPreference {
                config.preference = "contribution"
            }
            
            config.shouldSendOnboardingFromNormalWay = false
            config.isFromOnboardingFromNormalWay = true
            viewController.isAssociationGoal = self.userHome.association ?? false
            viewController.modalPresentationStyle = .fullScreen
            viewController.modalTransitionStyle = .coverVertical
            present(viewController, animated: true, completion: nil)
        }
    }

    private func launchEventLastDayVC(with event: Event) {
        let storyboard = UIStoryboard(name: "Main", bundle: nil)
        if let eventLastDayVC = storyboard.instantiateViewController(withIdentifier: "eventLastDay") as? EventLastDayViewController {
            eventLastDayVC.event = event
            eventLastDayVC.user = currentUser
            eventLastDayVC.modalPresentationStyle = .overCurrentContext
            self.present(eventLastDayVC, animated: true, completion: nil)
        }
    }
    
    func checkNotificationSettings() {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                if settings.authorizationStatus == .authorized {
                    AnalyticsLoggerManager.logEvent(name: has_user_activated_notif)
                } else {
                    AnalyticsLoggerManager.logEvent(name: has_user_disabled_notif)
                    let connectionCount = self.incrementConnectionCount()
                    if connectionCount == 1 || connectionCount == 4 || connectionCount == 9 {
                        self.presentNotificationDemandViewController()
                    }
                }
            }
        }
    }

    func incrementConnectionCount() -> Int {
        let defaults = UserDefaults.standard
        let currentCount = defaults.integer(forKey: "connectionCount")
        return currentCount
    }
    
    func presentNotificationDemandViewController() {
        if NotificationDisplayManager.shared.hasBeenDisplayed == false {
            NotificationDisplayManager.shared.hasBeenDisplayed = true
            let storyboard = UIStoryboard(name: StoryboardName.onboarding, bundle: nil)
            if let vc = storyboard.instantiateViewController(withIdentifier: "NotificationDemandViewController") as? NotificationDemandViewController {
                vc.modalPresentationStyle = .overFullScreen
                self.present(vc, animated: true, completion: nil)
            } else {
                print("ViewController with identifier 'NotificationDemandViewController' not found")
            }
        }
    }
    
    func checkForUpdates() {
        let appStoreURL = URL(string: "http://itunes.apple.com/lookup?bundleId=social.entourage.entourage")!
        let task = URLSession.shared.dataTask(with: appStoreURL) { (data, response, error) in
            guard error == nil, let data = data else { return }

            do {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let results = json["results"] as? [[String: Any]],
                   let appStoreVersion = results.first?["version"] as? String,
                   let currentVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
                   appStoreVersion.compare(currentVersion, options: .numeric) == .orderedDescending {
                    
                    DispatchQueue.main.async {
                        let alert = UIAlertController(title: "Mise à jour disponible",
                                                      message: "Une nouvelle version de l'application est disponible. Voulez-vous mettre à jour ?",
                                                      preferredStyle: .alert)
                        alert.addAction(UIAlertAction(title: "Mettre à jour", style: .default, handler: { _ in
                            if let url = URL(string: "itms-apps://itunes.apple.com/app/idYOUR_APP_ID"),
                               UIApplication.shared.canOpenURL(url) {
                                UIApplication.shared.open(url, options: [:], completionHandler: nil)
                            }
                        }))
                        alert.addAction(UIAlertAction(title: "Plus tard", style: .cancel, handler: nil))
                    }
                }
            } catch {
                print("Erreur lors de la vérification de la mise à jour de l'application : \(error)")
            }
        }
        task.resume()
    }
    
    func prepareUINotifAndAvatar() {
        ui_view_notif.layer.cornerRadius = 18
        ui_view_notif.clipsToBounds = true
        ui_image_user_avatar.layer.cornerRadius = 18
        ui_image_user_avatar.clipsToBounds = true
        ui_button_notif.addTarget(self, action: #selector(onNotifClick), for: .touchUpInside)
        ui_button_notif.accessibilityLabel = "a11y_notifications".a11y
        ui_image_user_avatar.isUserInteractionEnabled = true
        let tapGestureRecognizer = UITapGestureRecognizer(target: self, action: #selector(onAvatarClick))
        ui_image_user_avatar.addGestureRecognizer(tapGestureRecognizer)

        #if DEBUG
        ui_logo_entourage.isUserInteractionEnabled = true
        // prepareUINotifAndAvatar est rappelée à chaque refresh : on n'ajoute les gestes qu'une fois.
        if ui_logo_entourage.gestureRecognizers?.isEmpty != false {
            ui_logo_entourage.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(onLogoDebugTestNotifClick)))
            ui_logo_entourage.addGestureRecognizer(UILongPressGestureRecognizer(target: self, action: #selector(onLogoDebugWelcomeJourneyLongPress(_:))))
        }
        ui_logo_entourage.isAccessibilityElement = true
        ui_logo_entourage.accessibilityIdentifier = "home_logo"
        ui_logo_entourage.accessibilityLabel = "Entourage"
        #endif
    }

    #if DEBUG
    // Rejoue exactement le chemin d'une vraie notif in-app/push (voir NotificationsInAppViewController.didSelectRowAt)
    // pour vérifier le scroll + highlight sur un post précis sans attendre un vrai envoi backend.
    // Données de staging : groupe "Voisin Dijon" (id 286), post "Test pour click" (id 54621).
    @objc private func onLogoDebugTestNotifClick() {
        let notification = NotificationPushData(instanceName: "neighborhood", instanceId: 286, postId: 54621)
        DeepLinkManager.presentAction(notification: notification, presenter: self)
    }

    // Long click sur le logo : affiche / masque le tableau temporaire du parcours de bienvenue.
    @objc private func onLogoDebugWelcomeJourneyLongPress(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began else { return }
        WelcomeJourneyDebugPanel.toggle(in: self)
    }
    #endif

    @objc func onAvatarClick() {
        AnalyticsLoggerManager.logEvent(name: Action__Tab__Profil)
        let profileView = MyProfileView(viewModel: self.profileViewModel)
        self.profileViewModel.navigationDelegate = self
        let hc = MyProfileHostingController(rootView: profileView, viewModel: self.profileViewModel)
        hc.modalPresentationStyle = .fullScreen
        (self.tabBarController ?? self).present(hc, animated: true)
    }

    @IBAction func action_show_notifs(_ sender: Any) { onNotifClick() }

    @objc func onNotifClick() {
        AnalyticsLoggerManager.logEvent(name: Action__Home__Notif)
        if let navVC = UIStoryboard.init(name: StoryboardName.main, bundle: nil).instantiateViewController(withIdentifier: "notifsNav") as? UINavigationController {
            navVC.modalPresentationStyle = .fullScreen
            if let vc = navVC.topViewController as? NotificationsInAppViewController {
                vc.hasToShowDot =  notificationCount > 0
                vc.delegate = self
            }
            self.tabBarController?.present(navVC, animated: true)
        }
    }
    
    func configureDTO() {
        self.tableDTO.removeAll()
        self.updateTopView()

        var showInitialPedago = false
        if let user = UserDefaults.currentUser, let involvements = user.involvements, involvements.contains("resources") {
            showInitialPedago = true
        }

        // J14 / J30 : on décide avant le premier affichage pour que le parcours ne clignote pas.
        let stepsToAutoSkip = welcomeStepsToAutoSkipIfNeeded()

        let welcomeJourneyVM = WelcomeJourneyViewModel()
        welcomeJourneyVM.update(with: userHome.events, groupCount: userHome.neighborhoodParticipationsCount, journey: userHome.onboardingJourney)
        if !stepsToAutoSkip.isEmpty {
            // Retrait automatique (inactivité, plafond) : le parcours disparaît sans fenêtre de félicitations.
            welcomeJourneyVM.hideEntirely = true
            WelcomeCelebrationFlag.markShown(userId: UserDefaults.currentUser?.uuid)
            skipWelcomeSteps(stepsToAutoSkip)
        }
        #if DEBUG
        WelcomeJourneyDebugModel.shared.refresh(events: userHome.events ?? [], hiddenEntirely: welcomeJourneyVM.hideEntirely)
        #endif

        let isUserProOrTeam = (UserDefaults.currentUser?.partner != nil)
        let userId = UserDefaults.currentUser?.uuid

        let isHiddenByUser = isWelcomeJourneyHiddenOptimistically || WelcomeJourneyHiddenFlag.isHidden(userId: userId)
        let journeyIsShown = !welcomeJourneyVM.hideEntirely && !isUserProOrTeam && !isHiddenByUser
        if journeyIsShown {
            tableDTO.append(.cellWelcomeJourney(viewModel: welcomeJourneyVM))
        }
        // Fin du parcours (dernière étape franchie, retrait par le back) : l'appel au moteur parti pendant le parcours
        // n'a renvoyé que l'Explorer, on rappelle pour que la suggestion principale apparaisse tout de suite.
        let journeyJustEnded = welcomeJourneyWasShown && !journeyIsShown
        welcomeJourneyWasShown = journeyIsShown

        // EN-9945 : fenêtre de félicitations dès que les 4 étapes sont franchies (faites ou passées), une seule fois par
        // utilisateur, même si la dernière étape a été franchie ailleurs ou lors d'une session précédente. Pas de fenêtre si
        // le parcours est masqué par l'utilisateur ou retiré automatiquement (inactivité, plafond).
        if welcomeJourneyVM.shouldCelebrate && stepsToAutoSkip.isEmpty && !isUserProOrTeam && !isHiddenByUser
            && !WelcomeCelebrationFlag.hasBeenShown(userId: userId) && presentedViewController == nil {
            // Marquée « vue » AVANT l'affichage : jamais réaffichée, même si l'app est quittée pendant qu'elle est ouverte.
            WelcomeCelebrationFlag.markShown(userId: userId)
            DispatchQueue.main.async { [weak self] in
                guard let self = self, self.presentedViewController == nil else { return }
                let celebrationVC = WelcomeJourneyCelebrationPopupViewController()
                // Fermeture de la pop de félicitations : la home se recharge, la suggestion principale est rappelée
                // et on remonte en haut pour tout voir.
                celebrationVC.onDismiss = { [weak self] in self?.refreshHomeAfterCelebration() }
                celebrationVC.modalPresentationStyle = .overFullScreen
                celebrationVC.modalTransitionStyle = .crossDissolve
                self.present(celebrationVC, animated: true)
            }
        }

        suggestionInsertIndex = tableDTO.count
        tableDTO.append(contentsOf: suggestionRows())
        tableDTO.append(contentsOf: upcomingEventsRows())

        // Le parcours de bienvenue (carrousel) ne remplace plus la suggestion : elle est juste en dessous (EN-9938),
        // puis la partie basse (outils, contenus).
        tableDTO.append(.cellSolidarityTools)
        tableDTO.append(.cellDonation)

        if allPedagos.count > 0 {
            tableDTO.append(.cellTitleSeeAll(title: "home_v2_title_discover_contents".localized, seeAllType: .seeAllPedago))
            for pedago in allPedagos {
                tableDTO.append(.cellPedago(pedago: pedago))
            }
        }
        
        self.ui_table_view.reloadData()
        self.handleEnhancedOnboardingReturn()
        SVProgressHUD.dismiss()
        if journeyJustEnded { suggestionCoordinator.journeyRemovedOnServer() }
    }

    // MARK: - Suggestion (moteur « Votre prochain pas », EN-9473)

    /// Lignes de suggestion selon l'état : squelette pendant le chargement, rien si vide ou en erreur.
    func suggestionRows() -> [HomeV2DTO] {
        var rows = [HomeV2DTO]()
        switch suggestionCoordinator.state {
        case .loading:
            rows.append(.cellSuggestionHero(card: nil))
            rows.append(.cellSuggestionExplorer(accesses: nil))
        case .loaded(let payload):
            if let hero = payload.hero { rows.append(.cellSuggestionHero(card: hero)) }
            // Zéro accès : toute la zone (titre compris) est masquée, pas de titre orphelin.
            if !payload.explorer.isEmpty { rows.append(.cellSuggestionExplorer(accesses: payload.explorer)) }
        case .empty, .failed:
            break
        }
        return rows
    }

    func isSuggestionRow(_ row: HomeV2DTO) -> Bool {
        switch row {
        case .cellSuggestionHero, .cellSuggestionExplorer: return true
        default: return false
        }
    }

    func reloadSuggestionRows() {
        // Les sections d'origine ne dépendent plus de la réponse du moteur : seules les lignes de suggestion changent.
        guard let index = suggestionInsertIndex, index <= tableDTO.count else { return }
        tableDTO.removeAll(where: { isSuggestionRow($0) })
        tableDTO.insert(contentsOf: suggestionRows(), at: min(index, tableDTO.count))
        ui_table_view.reloadData()
    }

    // MARK: - Événements à venir (EN-9899, EN-9939)

    /// Une seule section, juste après les zones de suggestion (donc en tête de l'accueil, après le carrousel du parcours,
    /// quand il n'y a pas de suggestion) et avant les outils solidaires.
    func upcomingEventsRows() -> [HomeV2DTO] {
        guard let items = HomeUpcomingEvents.items(registered: registeredEvents, nearby: nearbyEvents) else { return [] }
        return [.cellUpcomingEvents(items: items)]
    }

    /// Met à jour la seule section « Événements à venir », sans reconstruire toute la home : elle se place juste avant les
    /// outils solidaires, donc sous les zones de suggestion.
    func reloadUpcomingEventsRow() {
        tableDTO.removeAll(where: { if case .cellUpcomingEvents = $0 { return true } else { return false } })
        // Résumé de la home pas encore reçu : `configureDTO` ajoutera la section.
        guard let toolsIndex = tableDTO.firstIndex(where: { if case .cellSolidarityTools = $0 { return true } else { return false } }) else {
            ui_table_view.reloadData()
            return
        }
        tableDTO.insert(contentsOf: upcomingEventsRows(), at: toolsIndex)
        ui_table_view.reloadData()
    }

    func initHome() {
        self.ui_label_subtitle.text = "home_v2_title".localized
        self.getNotif()
        self.loadUpcomingEvents()
    }
    
    func updateTopView() {
        if let _urlstr = userHome.avatarURL, let url = URL(string: _urlstr) {
            ui_image_user_avatar.sd_setImage(with: url, placeholderImage: UIImage.init(named: "placeholder_user"))
        } else {
            ui_image_user_avatar.image = UIImage.init(named: "placeholder_user")
        }
        
        if notificationCount == 0 {
            self.ui_image_notif.image = UIImage(named: "ic_notif_off")
            self.ui_view_notif.backgroundColor = UIColor.white
        } else {
            self.ui_image_notif.image = UIImage(named: "ic_notif_on")
            self.ui_view_notif.backgroundColor = UIColor.appOrangeDark
        }
        prepareUINotifAndAvatar()
    }
}

// MARK: - TableView Delegate and DataSource
extension HomeMainViewController: UITableViewDelegate, UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return tableDTO.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch tableDTO[indexPath.row] {
        case .cellTitle(let title, let subtitle):
            if let cell = ui_table_view.dequeueReusableCell(withIdentifier: "HomeV2CellTitle") as? HomeV2CellTitle {
                cell.selectionStyle = .none
                cell.configure(title: title, subtitle: subtitle)
                return cell
            }
        case .cellTitleSeeAll(let title, let seeAllType):
            if let cell = ui_table_view.dequeueReusableCell(withIdentifier: "HomeV2CellTitle") as? HomeV2CellTitle {
                cell.selectionStyle = .none
                cell.configure(title: title, subtitle: "", seeAllTitle: "home_v2_see_all".localized) { [weak self] in
                    self?.openSeeAll(seeAllType)
                }
                return cell
            }
        case .cellAction(let actions):
            if let cell = ui_table_view.dequeueReusableCell(withIdentifier: HomeActionHorizontalCollectionCell.identifier) as? HomeActionHorizontalCollectionCell {
                cell.selectionStyle = .none
                cell.delegate = self
                cell.configure(actions: actions)
                return cell
            }
        case .cellSeeAll(let seeAllType):
            if let cell = ui_table_view.dequeueReusableCell(withIdentifier: "HomeSeeAllCell") as? HomeSeeAllCell {
                cell.selectionStyle = .none
                cell.configure(type: seeAllType, isContrib: self.isContributionPreference)
                return cell
            }
        case .cellEvent(let events):
            if let cell = ui_table_view.dequeueReusableCell(withIdentifier: "HomeEventHorizontalCollectionCell") as? HomeEventHorizontalCollectionCell {
                cell.selectionStyle = .none
                cell.delegate = self
                cell.configure(events: events)
                return cell
            }
        case .cellGroup(let groups):
            if let cell = ui_table_view.dequeueReusableCell(withIdentifier: "HomeGroupHorizontalCollectionCell") as? HomeGroupHorizontalCollectionCell {
                cell.selectionStyle = .none
                cell.delegate = self
                cell.configure(groups: groups)
                return cell
            }
        case .cellPedago(let pedago):
            if let cell = ui_table_view.dequeueReusableCell(withIdentifier: "HomeCellPedago") as? HomeCellPedago {
                cell.selectionStyle = .none
                cell.configure(pedago: pedago)
                return cell
            }
        case .cellMap:
            if let cell = ui_table_view.dequeueReusableCell(withIdentifier: "HomeCellMapButton") as? HomeCellMapButton {
                cell.selectionStyle = .none
                cell.configure(title: "home_v2_button_map".localized)
                return cell
            }
        case .cellIAmLost(let helpType):
            if let cell = ui_table_view.dequeueReusableCell(withIdentifier: "HomeNeedHelpCell") as? HomeNeedHelpCell {
                cell.selectionStyle = .none
                cell.configure(homeNeedHelpType: helpType)
                return cell
            }
        case .cellInitialPedago(let pedagos):
            if let cell = ui_table_view.dequeueReusableCell(withIdentifier: "HomeInitialPedagogicHorizontalCell") as? HomeInitialPedagogicHorizontalCell {
                cell.selectionStyle = .none
                cell.delegate = self
                cell.configure(pedagos: pedagos)
                return cell
            }
        case .cellSolidarityTools:
            if let cell = tableView.dequeueReusableCell(withIdentifier: HomeSolidarityToolsCell.identifier) as? HomeSolidarityToolsCell {
                cell.selectionStyle = .none
                cell.delegate = self
                return cell
            }
        case .cellDonation:
            if let cell = tableView.dequeueReusableCell(withIdentifier: HomeCellDonation.identifier) as? HomeCellDonation {
                cell.onDonateTapped = { [weak self] in
                    self?.openDonationPage()
                }
                return cell
            }
        case .cellSuggestionHero(let card):
            if let cell = tableView.dequeueReusableCell(withIdentifier: SuggestionHeroCell.identifier) as? SuggestionHeroCell {
                cell.configure(card: card)
                cell.onPrimaryTapped = { [weak self] card in self?.suggestionCoordinator.primaryTapped(card) }
                cell.onBodyTapped = { [weak self] card in self?.suggestionCoordinator.bodyTapped(card) }
                cell.onLaterTapped = { [weak self] card in self?.suggestionCoordinator.laterTapped(card) }
                cell.onInfoTapped = { [weak self] card in
                    guard let self = self else { return }
                    self.suggestionCoordinator.infoTapped(card, from: self)
                }
                if let card = card { suggestionCoordinator.heroDidDisplay(card) }
                return cell
            }
        case .cellSuggestionExplorer(let accesses):
            if let cell = tableView.dequeueReusableCell(withIdentifier: SuggestionExplorerCell.identifier) as? SuggestionExplorerCell {
                cell.configure(accesses: accesses)
                cell.onAccessTapped = { [weak self] access in self?.suggestionCoordinator.explorerTapped(access) }
                if let accesses = accesses { suggestionCoordinator.explorerDidDisplay(accesses) }
                return cell
            }
        case .cellUpcomingEvents(let items):
            if let cell = tableView.dequeueReusableCell(withIdentifier: HomeMyEventsCell.identifier) as? HomeMyEventsCell {
                cell.configure(items: items)
                cell.onEventTapped = { [weak self] event in
                    AnalyticsLoggerManager.logEvent(name: Action_Home_Event_Detail)
                    self?.showEvent(eventId: event.uid)
                }
                cell.onSeeEventsTapped = { DeepLinkManager.showOutingListUniversalLink() }
                cell.onProposeEventTapped = { [weak self] in self?.showCreateEvent() }
                cell.onReadGuideTapped = { [weak self] in self?.showCreateEventGuide() }
                return cell
            }
        case .cellWelcomeJourney(let viewModel):
            if let cell = tableView.dequeueReusableCell(withIdentifier: HomeWelcomeJourneyCell.identifier) as? HomeWelcomeJourneyCell {
                viewModel.onStepTapped = { [weak self] stepType in
                    self?.handleWelcomeJourneyStep(stepType)
                }
                viewModel.onSkipTapped = { [weak self] stepType in
                    self?.handleWelcomeJourneySkip(stepType)
                }
                viewModel.onHideTapped = { [weak self, weak viewModel] in
                    self?.handleWelcomeJourneyHide(pending: viewModel?.pendingStepTypes ?? [])
                }
                cell.configure(viewModel: viewModel, parentViewController: self)
                return cell
            }
        }
        return UITableViewCell()
    }
    
    /// Une fois par session : renvoie les étapes à passer automatiquement (J14 sans connexion, J30 de compte),
    /// et mémorise la date de connexion. Vide si rien à faire ou si le summary n'est pas encore chargé.
    private func welcomeStepsToAutoSkipIfNeeded() -> [WelcomeJourneyStepType] {
        guard !hasEvaluatedWelcomeAutoSkip, userHome.id != 0 else { return [] }
        hasEvaluatedWelcomeAutoSkip = true

        let now = Date()
        // Le backend porte le retrait du parcours (14 jours sans étape franchie, 30 jours) : plus de règle locale.
        if userHome.onboardingJourney != nil {
            WelcomeJourneyAutoSkip.recordConnection(at: now)
            return []
        }
        let reason = WelcomeJourneyAutoSkip.reason(now: now,
                                                   lastConnection: WelcomeJourneyAutoSkip.lastConnection(),
                                                   accountCreation: UserDefaults.currentUser?.creationDate)
        let events = userHome.events ?? []
        let pending = WelcomeJourneyStepType.allCases.filter {
            WelcomeJourneyViewModel.state(of: $0, events: events) == .active
        }
        let isProOrTeam = UserDefaults.currentUser?.partner != nil

        guard reason != nil, !isProOrTeam, !pending.isEmpty else {
            WelcomeJourneyAutoSkip.recordConnection(at: now)
            return []
        }
        #if DEBUG
        WelcomeJourneyDebugModel.shared.log("Auto-skip \(reason == .inactiveFor14Days ? "J14" : "J30") → \(pending.map(\.identifier).joined(separator: ","))")
        #endif
        return pending
    }

    /// Envoie un skip par étape, puis recharge la home. La date de connexion n'est mémorisée que si tout a réussi,
    /// sinon la règle sera réévaluée au prochain lancement.
    private func skipWelcomeSteps(_ types: [WelcomeJourneyStepType]) {
        let group = DispatchGroup()
        var hasFailure = false
        for type in types {
            group.enter()
            HomeService.postOnboardingStepSkipped(step: type.skipApiStep) { error in
                if error != nil { hasFailure = true }
                group.leave()
            }
        }
        group.notify(queue: .main) { [weak self] in
            if !hasFailure {
                WelcomeJourneyAutoSkip.recordConnection()
            }
            self?.initHome()
        }
    }

    /// "Passer cette étape" : prévient le backend puis recharge le summary pour afficher l'état "Passée".
    private func handleWelcomeJourneySkip(_ stepType: WelcomeJourneyStepType) {
        #if DEBUG
        WelcomeJourneyDebugModel.shared.log("Tap « Passer » → \(stepType.skipApiStep)")
        #endif
        // Mise à jour optimiste : l'étape passe en "Passée" tout de suite, sans attendre le POST
        // ni le rechargement complet de la home (une dizaine d'appels en chaîne). Le prochain
        // `home/summary` renverra de toute façon l'event `*_skipped`.
        let previousEvents = userHome.events
        let previousJourney = userHome.onboardingJourney
        var events = previousEvents ?? []
        if !events.contains(stepType.skippedEvent) { events.append(stepType.skippedEvent) }
        userHome.events = events
        userHome.onboardingJourney = previousJourney?.markingSkipped(step: stepType.skipApiStep)
        configureDTO()

        HomeService.postOnboardingStepSkipped(step: stepType.skipApiStep) { [weak self] error in
            #if DEBUG
            WelcomeJourneyDebugModel.shared.log("POST onboarding_step_skipped(\(stepType.skipApiStep)) → \(error == nil ? "OK" : "ERREUR")")
            #endif
            guard error != nil, let self = self else { return }
            // Échec : on remet l'étape "à faire" pour ne pas afficher un état que le backend ne connaît pas.
            self.userHome.events = previousEvents
            self.userHome.onboardingJourney = previousJourney
            self.configureDTO()
        }
    }

    /// « Masquer le parcours » confirmé : le parcours disparaît tout de suite. Le backend le retire pour de bon
    /// (`onboarding_journey_hidden`) ; s'il ne porte pas encore l'état du parcours, ou en cas d'échec réseau, le masquage
    /// est mémorisé localement et les étapes restantes sont passées côté backend pour couper les relances.
    private func handleWelcomeJourneyHide(pending: [WelcomeJourneyStepType]) {
        #if DEBUG
        WelcomeJourneyDebugModel.shared.log("Masquer le parcours → \(userHome.onboardingJourney != nil ? "onboarding_journey_hidden" : "passe " + pending.map(\.identifier).joined(separator: ","))")
        #endif

        guard userHome.onboardingJourney != nil else {
            hideWelcomeJourneyLocally(skipping: pending)
            return
        }

        isWelcomeJourneyHiddenOptimistically = true
        configureDTO()

        HomeService.postOnboardingJourneyHidden { [weak self] journey, error in
            guard let self = self else { return }
            if error != nil {
                self.hideWelcomeJourneyLocally(skipping: pending)
            } else {
                if let journey = journey { self.userHome.onboardingJourney = journey }
                // Le moteur ne sert la card qu'une fois le parcours retiré côté backend : on le rappelle maintenant.
                self.suggestionCoordinator.journeyRemovedOnServer()
            }
        }
    }

    private func hideWelcomeJourneyLocally(skipping pending: [WelcomeJourneyStepType]) {
        WelcomeJourneyHiddenFlag.markHidden(userId: UserDefaults.currentUser?.uuid)
        configureDTO()

        for type in pending {
            HomeService.postOnboardingStepSkipped(step: type.skipApiStep) { _ in }
        }
    }

    private func handleWelcomeJourneyStep(_ stepType: WelcomeJourneyStepType) {
        #if DEBUG
        WelcomeJourneyDebugModel.shared.log("Tap étape → \(stepType.identifier)")
        #endif
        switch stepType {
        case .video:
            let modalVC = WelcomeVideoModalViewController()
            modalVC.modalPresentationStyle = .overFullScreen
            modalVC.modalTransitionStyle = .crossDissolve
            modalVC.onComplete = { [weak self] in
                self?.initHome()
            }
            modalVC.onDismissOnly = { [weak self] in
                self?.initHome()
            }
            self.present(modalVC, animated: true)

        case .nationalGroups:
            let vc = WelcomeNationalGroupsListViewController()
            vc.modalPresentationStyle = .fullScreen
            vc.onDismiss = { [weak self] in self?.initHome() }
            self.present(vc, animated: true)

        case .webinar:
            let vc = WelcomeEventsListViewController()
            vc.eventType = .firstStep
            vc.modalPresentationStyle = .fullScreen
            vc.onDismiss = { [weak self] in self?.initHome() }
            self.present(vc, animated: true)

        case .papotages:
            // Étape « premier événement » : page événements classique, sans filtre.
            NotificationCenter.default.post(name: NSNotification.Name(rawValue: kNotificationEventShowDiscover), object: nil)
        }
    }

    /// Ouvre la liste complète d'une section (lien « Voir tout » de l'en-tête ou ligne « Voir tous… »).
    func openSeeAll(_ seeAllType: seeAllCellType) {
        switch seeAllType {
        case .seeAllDemand:
            if isContributionPreference {
                AnalyticsLoggerManager.logEvent(name: Action_Home_Contrib_All)
                DeepLinkManager.showContribListUniversalLink()
            } else {
                AnalyticsLoggerManager.logEvent(name: Action_Home_Demand_All)
                DeepLinkManager.showDemandListUniversalLink()
            }
        case .seeAllEvent:
            AnalyticsLoggerManager.logEvent(name: Action_Home_Event_All)
            DeepLinkManager.showOutingListUniversalLink()
        case .seeAllGroup:
            AnalyticsLoggerManager.logEvent(name: Action_Home_Group_All)
            DeepLinkManager.showNeiborhoodListUniversalLink()
        case .seeAllPedago:
            AnalyticsLoggerManager.logEvent(name: Action__Home__Pedago)
            DeepLinkManager.showRessourceListUniversalLink()
        }
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        switch tableDTO[indexPath.row] {
        case .cellTitle(_, _): return
        case .cellAction(_): return
        case .cellTitleSeeAll(_, _): return
        case .cellSeeAll(let seeAllType):
            openSeeAll(seeAllType)
        case .cellEvent(_): return
        case .cellGroup(_): return
        case .cellPedago(let pedago):
            AnalyticsLoggerManager.logEvent(name: Action_Home_Article)
            showPedagogic(pedagogic: pedago)
        case .cellMap:
            AnalyticsLoggerManager.logEvent(name: Action__Home__Map)
            self.showAllPois()
        case .cellIAmLost(let helpType):
            switch helpType {
            case .createEvent:
                AnalyticsLoggerManager.logEvent(name: Action_Home_CreateEvent)
                showPedagogic(pedagogic: pedagoCreateEvent!)
            case .createGroup:
                AnalyticsLoggerManager.logEvent(name: Action_Home_CreateGroup)
                showPedagogic(pedagogic: pedagoCreateGroup!)
            }
        case .cellInitialPedago(_): return
        case .cellSolidarityTools: return
        case .cellDonation: return
        case .cellSuggestionHero(_): return
        case .cellSuggestionExplorer(_): return
        case .cellUpcomingEvents(_): return
        case .cellWelcomeJourney(_): return
        }
    }

    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        switch tableDTO[indexPath.row] {
        case .cellTitle(_, _): return UITableView.automaticDimension
        case .cellTitleSeeAll(_, _): return UITableView.automaticDimension
        case .cellAction(_): return 215
        case .cellSeeAll(_): return UITableView.automaticDimension
        case .cellEvent(_): return 240
        case .cellGroup(_): return 152
        case .cellPedago(_): return UITableView.automaticDimension
        case .cellMap: return UITableView.automaticDimension
        case .cellIAmLost(_): return UITableView.automaticDimension
        case .cellInitialPedago(_): return 115
        case .cellSolidarityTools: return UITableView.automaticDimension
        case .cellDonation: return UITableView.automaticDimension
        case .cellSuggestionHero(_): return UITableView.automaticDimension
        case .cellSuggestionExplorer(_): return UITableView.automaticDimension
        case .cellUpcomingEvents(_): return UITableView.automaticDimension
        case .cellWelcomeJourney(_): return UITableView.automaticDimension
        }
    }
}

// MARK: - API Calls
extension HomeMainViewController {
    func getNotif() {
        HomeService.getNotificationsCount { count, error in
            self.notificationCount = count ?? 0
            self.getMyGroups()
        }
    }
    
    func getDemandes() {
        if isContributionPreference {
            ActionsService.getAllActions(isContrib: true, currentPage: 1, per: 3, filtersLocation: currentLocationFilter.getfiltersForWS(), filtersSections: currentSectionsFilter.getallSectionforWS()) { actions, error in
                if let actions = actions {
                    self.allDemands.removeAll()
                    self.allDemands.append(contentsOf: actions)
                }
                self.getInitialPedagos()
            }
        } else {
            ActionsService.getAllActions(isContrib: false, currentPage: 1, per: 3, filtersLocation: currentLocationFilter.getfiltersForWS(), filtersSections: currentSectionsFilter.getallSectionforWS()) { actions, error in
                if let actions = actions {
                    self.allDemands.removeAll()
                    self.allDemands.append(contentsOf: actions)
                }
                self.getInitialPedagos()
            }
        }
    }
    func getUserInfo() {
        guard let _userid = UserDefaults.currentUser?.uuid else {return}
        UserService.getUnreadCountForUser { unreadCount, error in
            if let unreadCount = unreadCount {
                UserDefaults.badgeCount = unreadCount.0
                UserDefaults.groupBadgeCount = unreadCount.1
                NotificationCenter.default.post(name: NSNotification.Name(kNotificationMessagesUpdateCount), object: nil)
            }
        }
    }
    
    func getInitialPedagos() {
        HomeService.getInitialResources { resources, error in
          if let resources = resources {
            self.initialPedagos.removeAll()
            var pedagoReads = [PedagogicResource]()
            for resource in resources {
              if resource.isRead == false {
                pedagoReads.append(resource)
              }
            }
            for pedagoRead in pedagoReads {
              self.initialPedagos.append(pedagoRead)
            }
          }
            self.configureDTO()
        }
      }
    
    func getMyGroups() {
        guard let token = UserDefaults.currentUser?.uuid else { return }
        NeighborhoodService.getNeighborhoodsForUserId(token, currentPage: 1, per: 10, completion: { groups, error in
            if let groups = groups {
                self.allGroups.removeAll()
                self.allGroups.append(contentsOf: groups)
            }
            self.getEvents()
        })
    }
    
    func getEvents() {
        EventService.getAllEventsDiscover(currentPage: 1, per: 10, filters: currentFilter.getfiltersForWS()) { events, error in
            if let events = events {
                self.allEvents.removeAll()
                self.allEvents.append(contentsOf: events)
            }
            self.getPedago()
        }
    }
    
    func getPedago() {
        HomeService.getResources { resources, error in
            if let resources = resources {
                self.allPedagos.removeAll()
                var pedagoReads = [PedagogicResource]()
                for resource in resources {
                    if resource.isRead == false {
                        pedagoReads.append(resource)
                    }
                }
                for pedagoRead in pedagoReads {
                    self.allPedagos.append(pedagoRead)
                    if self.allPedagos.count >= 3 {
                        break
                    }
                }
                #if DEBUG
                for pedago in resources {
                    if pedago.id == 32 {
                        self.pedagoCreateEvent = pedago
                    } else if pedago.id == 33 {
                        self.pedagoCreateGroup = pedago
                    }
                }
                #else
                for pedago in resources {
                    if pedago.id == 15 {
                        self.pedagoCreateEvent = pedago
                    } else if pedago.id == 37 {
                        self.pedagoCreateGroup = pedago
                    }
                }
                #endif
            }
            self.getHomeDetail()
        }
    }
    
    /// Charge les deux listes en parallèle et met la section à jour à l'arrivée de chacune. Ni l'une ni l'autre ne bloque l'accueil.
    func loadUpcomingEvents() {
        // Inscrits : `GET users/me/outings`, première page seulement ; annulés et terminés sont filtrés au moment de la fusion.
        // Échec : on garde ce qui était affiché, et rien du tout au premier chargement (pas de titre orphelin).
        EventService.getAllEventsForUser(currentPage: 1, per: 50) { [weak self] events, error in
            guard let self = self, let events = events, error == nil else { return }
            self.registeredEvents = events
            self.reloadUpcomingEventsRow()
        }
        // Proches : exactement l'appel par défaut de l'onglet Événements (mêmes rayon et coordonnées, mêmes valeurs de repli),
        // pour que la home et l'onglet montrent les mêmes événements.
        let user = UserDefaults.currentUser
        EventService.getSuggestFilteredEvents(
            currentPage: 1,
            per: 10,
            radius: Float(user?.radiusDistance ?? 40),
            latitude: Float(user?.addressPrimary?.latitude ?? 0),
            longitude: Float(user?.addressPrimary?.longitude ?? 0),
            selectedItem: [],
            eventTypes: [],
            isOnline: nil
        ) { [weak self] events, error in
            guard let self = self, let events = events, error == nil else { return }
            self.nearbyEvents = events
            self.reloadUpcomingEventsRow()
        }
    }

    /// Lien « Lire le guide pour organiser un événement » de l'état vide : la fiche pédagogique « créer un événement »
    /// (identifiants déjà codés dans `getPedago`, sans passer par `resources/tag/outing` qui la marquerait comme lue).
    /// Si les ressources ne sont pas encore chargées, on ouvre la liste des contenus pédagogiques.
    func showCreateEventGuide() {
        if let guide = pedagoCreateEvent {
            showPedagogic(pedagogic: guide)
        } else {
            DeepLinkManager.showRessourceListUniversalLink()
        }
    }

    func getHomeDetail() {
        HomeService.getUserHome { [weak self] userHome, error in
            if let userHome = userHome {
                self?.userHome = userHome
                AppSignableManager.shared.updateFromHome(userHome: userHome)
                if userHome.preference == "contribution" {
                    self?.isContributionPreference = true
                } else {
                    self?.isContributionPreference = false
                }
                let config = EnhancedOnboardingConfiguration.shared
                config.preference = userHome.preference ?? ""
                AppManager.shared.isContributionPreference = self?.isContributionPreference ?? false
                
                if userHome.unclosedAction != nil {
                    self?.showPopUpAction(actionType: (userHome.unclosedAction?.actionType)!, title: (userHome.unclosedAction?.title)!)
                }
            }
            self?.getDemandes()
        }
    }
    
    func loadMetadatas() {
        MetadatasService.getMetadatas { error in
            Logger.print("***** return get metadats ? \(error)")
        }
    }
    
    func showPopUpAction(actionType: String, title: String) {
        let actionId = self.userHome.unclosedAction?.id
        AnalyticsLoggerManager.logEvent(name: View__StateDemandPop__Day10)

        let sb = UIStoryboard.init(name: StoryboardName.main, bundle: nil)
        if actionType == "solicitation" {
            if let vc = sb.instantiateViewController(withIdentifier: "ActionPasseOneDemand") as? ActionPasseOneDemand {
                vc.setContent(content: title)
                vc.setActionId(actionId: actionId)
                vc.setActionType(actionType: actionType)
                if let currentVc = AppState.getTopViewController() as? HomeMainViewController {
                    currentVc.present(vc, animated: true)
                }
            }
        }
        if actionType == "contribution" {
            if let vc = sb.instantiateViewController(withIdentifier: "ActionPassedOneContrib") as? ActionPassedOneContrib {
                vc.setContent(content: title)
                vc.setActionId(actionId: actionId)
                vc.setActionType(actionType: actionType)
                if let currentVc = AppState.getTopViewController() as? HomeMainViewController {
                    currentVc.present(vc, animated: true)
                }
            }
        }
    }
}

// MARK: - HomeSolidarityToolsCellDelegate
extension HomeMainViewController: HomeSolidarityToolsCellDelegate {
    func onMapTapped() {
        AnalyticsLoggerManager.logEvent(name: Action__Home__Map)
        self.showAllPois()
    }

    func onPedagoTapped() {
        AnalyticsLoggerManager.logEvent(name: Action__Home__Pedago)
        DeepLinkManager.showRessourceListUniversalLink()
    }

    func onEthicsTapped() {
        let isProd = EnvironmentConfigurationManager.sharedInstance.runsOnProduction
        let urlString = isProd ? "https://www.entourage.social/app/resources/eMU_InNSSJbE" : "https://preprod.entourage.social/app/resources/87203debda8b"
        if let _url = URL(string: urlString){
            WebLinkManager.openUrl(url: _url, openInApp: true, presenterViewController: AppState.getTopViewController())
        }
    }
}

// MARK: - Click Handlers
extension HomeMainViewController {
    func showAction(actionId: Int, isContrib: Bool, isAfterCreation: Bool = false, action: Action? = nil) {
        DeepLinkManager.showAction(id: actionId, isContrib: isContrib)
    }
    
    func showPedagogic(pedagogic: PedagogicResource) {
        if let vc = storyboard?.instantiateViewController(withIdentifier: "pedagoDetailVC") as? PedagogicDetailViewController {
            vc.urlWebview = pedagogic.url
            vc.resourceId = pedagogic.id
            vc.isRead = pedagogic.isRead
            vc.htmlBody = pedagogic.bodyHtml
            AnalyticsLoggerManager.logEvent(name: Pedago_View_card)
            self.navigationController?.pushViewController(vc, animated: true)
        }
    }
    
    func showWelcomeNationalGroupSnackbar() {
        // Simple toast style snackbar as requested.
        // It triggers the navigation when tapped.
        let window = UIApplication.shared.windows.filter({$0.isKeyWindow}).first
        let safeBottom = window?.safeAreaInsets.bottom ?? 0

        let snackbar = UIButton(type: .system)
        snackbar.setTitle("welcome_national_groups_snackbar".localized, for: .normal)
        snackbar.setTitleColor(.white, for: .normal)
        snackbar.titleLabel?.font = ApplicationTheme.getFontNunitoRegular(size: 14)
        snackbar.backgroundColor = UIColor(named: "orange_app")
        snackbar.layer.cornerRadius = 8
        snackbar.frame = CGRect(x: 20, y: self.view.frame.height - safeBottom - 100, width: self.view.frame.width - 40, height: 50)

        snackbar.addTarget(self, action: #selector(onWelcomeNationalGroupSnackbarTapped(_:)), for: .touchUpInside)

        self.view.addSubview(snackbar)

        UIView.animate(withDuration: 4.0, delay: 0, options: .curveEaseInOut) {
            snackbar.alpha = 0.99
        } completion: { _ in
            UIView.animate(withDuration: 0.5) {
                snackbar.alpha = 0
            } completion: { _ in
                snackbar.removeFromSuperview()
            }
        }
    }

    @objc func onWelcomeNationalGroupSnackbarTapped(_ sender: UIButton) {
        sender.removeFromSuperview()
        DeepLinkManager.showNeiborhoodListUniversalLink()
    }

    func openDonationPage() {
        AnalyticsLoggerManager.logEvent(name: Click_Home_Donation_Banner)
        if let url = URL(string: "http://don.entourage.social/?cid=97") {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }

    func showAllPois(airConditionedFilter: Bool = false) {
        let sb = UIStoryboard.init(name: StoryboardName.solidarity, bundle: nil)
        if let vc = sb.instantiateViewController(withIdentifier: "MainGuide") as? MainGuideViewController {
            vc.isFromDeeplink = true
            vc.isAirConditionedFilterOn = airConditionedFilter
            let navVc = UINavigationController()
            navVc.modalPresentationStyle = .fullScreen
            navVc.addChild(vc)
            self.navigationController?.present(navVc, animated: true)
        }
    }
    
    func showUserProfile(id: Int) {
        DeepLinkManager.showUser(userId: id)
    }
    
    func showEvent(eventId: Int, isAfterCreation: Bool = false, event: Event? = nil) {
        if let navVc = UIStoryboard.init(name: StoryboardName.event, bundle: nil).instantiateViewController(withIdentifier: "eventDetailNav") as? UINavigationController, let vc = navVc.topViewController as? EventDetailFeedViewController {
            vc.eventId = eventId
            vc.event = event
            vc.isAfterCreation = isAfterCreation
            vc.modalPresentationStyle = .fullScreen
            self.tabBarController?.present(navVc, animated: true, completion: nil)
            return
        }
    }
    
    func showCreateEvent() {
        AnalyticsLoggerManager.logEvent(name: Action__Event__New)
        let navVC = UIStoryboard.init(name: StoryboardName.eventCreate, bundle: nil).instantiateViewController(withIdentifier: "eventCreateVCMain") as! EventCreateMainViewController
        navVC.parentController = self.tabBarController
        navVC.modalPresentationStyle = .fullScreen
        self.tabBarController?.present(navVC, animated: true)
    }

    func showNeighborhood(neighborhoodId: Int, isAfterCreation: Bool = false, isShowCreatePost: Bool = false, neighborhood: Neighborhood? = nil) {
        let sb = UIStoryboard.init(name: StoryboardName.neighborhood, bundle: nil)
        if let nav = sb.instantiateViewController(withIdentifier: "neighborhoodDetailNav") as? UINavigationController, let vc = nav.topViewController as? NeighborhoodDetailViewController {
            vc.isAfterCreation = isAfterCreation
            vc.neighborhoodId = neighborhoodId
            vc.isShowCreatePost = isShowCreatePost
            vc.neighborhood = neighborhood
            self.navigationController?.present(nav, animated: true)
        }
    }
    
    func checkAndCreateCookieIfNotExists() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: "isTranslatedByDefault") == nil {
            defaults.set(true, forKey: "isTranslatedByDefault")
        }
    }
    
    func showResources() {
        if let vc = storyboard?.instantiateViewController(withIdentifier: "listPedagoNav") {
            self.navigationController?.present(vc, animated: true)
        }
    }
    
    func showNeighborhoodDetailWithCreatePost(id: Int, group: Neighborhood) {
        DeepLinkManager.showNeighborhoodDetailWithCreatePost(id: id, group: group)
    }
    
    func showAllNeighborhoods() {
        NotificationCenter.default.post(name: NSNotification.Name(rawValue: kNotificationNeighborhoodShowDiscover), object: nil)
    }
}

// MARK: - HomeInitialPedagoCCDelegate
extension HomeMainViewController: HomeInitialPedagoCCDelegate {
    func goToPedago(pedago: PedagogicResource) {
        if let index = initialPedagos.firstIndex(where: { $0.id == pedago.id }) {
            initialPedagos.remove(at: index)
        }
        configureDTO()
        showPedagogic(pedagogic: pedago)
    }
}

// MARK: - HomeEventHCCDelegate
extension HomeMainViewController: HomeEventHCCDelegate {
    func goToMyEventHomeCell(event: Event) {
        showEvent(eventId: event.uid)
    }
}

// MARK: - HomeGroupCCDelegate
extension HomeMainViewController: HomeGroupCCDelegate {
    func goToMyGroup(group: Neighborhood) {
        showNeighborhood(neighborhoodId: group.uid)
    }
}

// MARK: - SFSafariViewControllerDelegate
extension HomeMainViewController: SFSafariViewControllerDelegate {
    func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
    }
}

// MARK: - WelcomeOneDelegate
extension HomeMainViewController: WelcomeOneDelegate {
    func onClickedLink() {
        AnalyticsLoggerManager.logEvent(name: Action_WelcomeOfferHelp_Day1)
        showResources()
    }
}

// MARK: - WelcomeTwoDelegate
extension HomeMainViewController: WelcomeTwoDelegate {
    func goMyGroup(id: Int, group: Neighborhood) {
        showNeighborhoodDetailWithCreatePost(id: id, group: group)
    }
    
    func goGroupList() {
        self.showAllNeighborhoods()
    }
}

// MARK: - WelcomeThreeDelegate
extension HomeMainViewController: WelcomeThreeDelegate {
}

// MARK: - MJAlertControllerDelegate
extension HomeMainViewController: MJAlertControllerDelegate {
    func validateLeftButton(alertTag: MJAlertTAG) {
        switch alertTag {
        case .Logout, .Suppress:
            break
        default:
            let actionId = self.userHome.unclosedAction?.id
            
            DispatchQueue.main.async {
                let sb = UIStoryboard.init(name: StoryboardName.main, bundle: nil)
                if let vc = sb.instantiateViewController(withIdentifier: "ActionPassedTwoVC") as? ActionPassedTwoVC {
                    if actionId != nil {
                        vc.setActionId(id: actionId!)
                    }
                    if let currentVc = AppState.getTopViewController() as? HomeMainViewController {
                        currentVc.present(vc, animated: true)
                    }
                }
            }
        }
    }
    
    func validateRightButton(alertTag: MJAlertTAG) {
        switch alertTag {
        case .Logout:
            NotificationCenter.default.post(name: NSNotification.Name(notificationLoginError), object: self)
        case .Suppress:
            UserService.deleteUserAccount { error in
                if let error = error {
                    let errorMessage = String.init(format: "params_account_not_deleted".localized, error.message)
                    SVProgressHUD.show(withStatus: errorMessage)
                    return
                }
                NotificationCenter.default.post(name: NSNotification.Name(notificationLoginError), object: self)
                SVProgressHUD.show(withStatus:"params_account_deleted".localized)
            }
        default:
            let actionType = self.userHome.unclosedAction?.actionType!
            let actionId = self.userHome.unclosedAction?.id
            DispatchQueue.main.async {
                let sb = UIStoryboard.init(name: StoryboardName.main, bundle: nil)
                if let vc = sb.instantiateViewController(withIdentifier: "ActionPassedOneVC") as? ActionPassedOneVC {
                    if actionId != nil {
                        vc.setActionId(id: actionId!)
                    }
                    if actionType != nil {
                        vc.setActionType(actionType: actionType!)
                    }
                    if let currentVc = AppState.getTopViewController() as? HomeMainViewController {
                        currentVc.present(vc, animated: true)
                    }
                }
            }
        }
    }
}

// MARK: - ScrollView Animation
extension HomeMainViewController: UIScrollViewDelegate {
    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        if scrollView.contentOffset.y > 0 {
            if ui_drivable_top_constraint.constant != 5 {
                UIView.animate(withDuration: 0.3) {
                    self.ui_drivable_top_constraint.constant = 5
                    self.ui_drivable_table_view_top_constraint.constant = 15
                    self.ui_label_subtitle.alpha = 0
                    self.view.layoutIfNeeded()
                }
            }
        } else {
            if ui_drivable_top_constraint.constant != 20 {
                UIView.animate(withDuration: 0.3) {
                    self.ui_drivable_top_constraint.constant = 20
                    self.ui_drivable_table_view_top_constraint.constant = 40
                    self.ui_label_subtitle.alpha = 1
                    self.view.layoutIfNeeded()
                }
            }
        }
    }
}

// MARK: - PlaceViewControllerDelegate
extension HomeMainViewController: PlaceViewControllerDelegate {
    func modifyPlace(currentlocation: CLLocationCoordinate2D?, currentLocationName: String?, googlePlace: GMSPlace?) {
        if let gplace = googlePlace, let placeId = gplace.placeID {
            UserService.updateUserAddressWith(placeId: placeId, isSecondaryAddress: false) { error in
            }
        }
    }
}

// MARK: - SimpleAlertClick
extension HomeMainViewController: SimpleAlertClick {
    func onClickMainButton() {
        let sb = UIStoryboard(name: "ProfileParams", bundle: nil)
        if let vc = sb.instantiateViewController(withIdentifier: "place_choose_vc") as? ParamsChoosePlaceViewController {
            vc.placeVCDelegate = self
            self.navigationController?.present(vc, animated: true)
        }
    }
}

// MARK: - Phase3fromAppDelegate
extension HomeMainViewController: Phase3fromAppDelegate {
    func sendOnboardingEnd() {
        let storyboard = UIStoryboard(name: "Onboarding", bundle: nil)
        if let onboardingVC = storyboard.instantiateViewController(withIdentifier: "OnboardingEndViewController") as? OnboardingEndViewController {
            self.present(onboardingVC, animated: true, completion: nil)
        }
    }
    
    func updatePreference(userType: UserType) {
        var _user = currentUser
        _user?.goal = userType.getGoalString()
        UserService.updateUser(user: _user) { [weak self] user, error in
            SVProgressHUD.dismiss()
            if let user = user {
                self?.currentUser = user
            }
        }
    }
    
    func updateLoc(currentlocation: CLLocationCoordinate2D?, currentLocationName: String?, googlePlace: GMSPlace?) {
        if let _place = googlePlace, let placeId = _place.placeID {
            UserService.updateUserAddressWith(placeId: placeId, isSecondaryAddress: false) { [weak self] error in
                SVProgressHUD.dismiss()
            }
        }
    }
}

// MARK: - NotificationDelegate
extension HomeMainViewController: NotificationDelegate {
    func onEventLastDay(id: Int) {
        self.getEventAndLaunchPopup(eventId: String(id))
    }
}

extension HomeMainViewController: PopupBienCommunViewControllerDelegate {
    func didVote() {
        if let url = URL(string: "https://bit.ly/3Z2tOB5") {
            WebLinkManager.openUrl(url: url, openInApp: true, presenterViewController: AppState.getTopViewController())
        }
    }
}

extension HomeMainViewController: MyProfileNavigationDelegate, ImageReUpLoadDelegate, UserProfileDetailDelegate, ProfileLanguageCloseDelegate {
    func dismiss() {
        self.dismiss(animated: true, completion: nil)
    }

    func showImagePicker() {
        let sb = UIStoryboard(name: StoryboardName.profileParams, bundle: nil)
        if let navVC = sb.instantiateViewController(withIdentifier: "editProfilePhotoNav") as? UINavigationController,
           let editPhotoVC = navVC.topViewController as? UserPhotoAddViewController {
            editPhotoVC.pictureSettingDelegate = self
            AppState.getTopViewController()?.present(navVC, animated: true, completion: nil)
        }
    }

    func showProfileEditor(user: User?) {
        let sb = UIStoryboard.init(name: StoryboardName.profileParams, bundle: nil)
        if let navVC = sb.instantiateViewController(withIdentifier: "editProfileMainNav") as? UINavigationController,
           let editVC = navVC.topViewController as? ProfileEditorViewController {
            editVC.profilFullDelegate = self
            editVC.currentUser = user
            navVC.modalPresentationStyle = .fullScreen
            AppState.getTopViewController()?.present(navVC, animated: true)
        }
    }

    func reloadOnImageUpdate() {
        profileViewModel.loadData()
    }

    func showMessage(message: String, imageName: String?) {
        // Implementation for UserProfileDetailDelegate
    }

    func onDismiss() {
        // Implementation for ProfileLanguageCloseDelegate
    }

    func showPartnerDetails(partner: Partner) {
        guard let navVc = UIStoryboard(name: StoryboardName.partnerDetails, bundle: nil).instantiateInitialViewController() as? UINavigationController,
              let vc = navVc.topViewController as? PartnerDetailViewController else { return }
        if let id = partner.aid {
            vc.partnerId = id
        } else {
            vc.partner = partner
        }
        DispatchQueue.main.async {
            AppState.getTopViewController()?.present(navVc, animated: true)
        }
    }

    func showConversation(conversation: Conversation?) {
        DispatchQueue.main.async {
            if let convId = conversation?.uid {
                let sb = UIStoryboard.init(name: StoryboardName.messages, bundle: nil)
                if let vc = sb.instantiateViewController(withIdentifier: "detailMessagesVC") as? ConversationDetailMessagesViewController {
                    vc.setupFromOtherVC(conversationId: convId, title: conversation?.title, isOneToOne: true, conversation: conversation)
                    AppState.getTopViewController()?.present(vc, animated: true)
                }
            }
        }
    }

    func showReportUser(user: User?) {
        if let vc = UIStoryboard.init(name: StoryboardName.userDetail, bundle: nil)
            .instantiateViewController(withIdentifier: "reportUserMainVC") as? ReportUserMainViewController {
            vc.user = user
            vc.parentDelegate = self
            DispatchQueue.main.async {
                AppState.getTopViewController()?.present(vc, animated: true)
            }
        }
    }

    func openEnhancedOnboarding(mode: EnhancedOnboardingMode) {
        EnhancedOnboardingConfiguration.shared.isInterestsFromSetting = true
        let storyboard = UIStoryboard(name: "EnhancedOnboarding", bundle: nil)
        if let vc = storyboard.instantiateViewController(withIdentifier: "enhancedOnboarding") as? EnhancedViewController {
            vc.mode = mode
            vc.isAssociationGoal = (self.currentUser?.partner != nil)
            vc.modalPresentationStyle = .fullScreen
            AppState.getTopViewController()?.present(vc, animated: true, completion: nil)
        }
    }

    /// Langue retirée de l'app (allemand, polonais, roumain, ukrainien) : l'utilisateur est envoyé vers le choix de
    /// langue des paramètres, qu'il ne peut pas quitter avant d'avoir choisi.
    private func presentMandatoryLanguageChoiceIfNeeded() {
        guard LanguageManager.needsLanguageReselection(), presentedViewController == nil else { return }
        let sb = UIStoryboard.init(name: StoryboardName.profileParams, bundle: nil)
        guard let vc = sb.instantiateViewController(withIdentifier: "language") as? ProfileLanguageChooseViewController else { return }
        vc.fromSettings = true
        vc.isLanguageMandatory = true
        vc.modalPresentationStyle = .fullScreen
        present(vc, animated: true, completion: nil)
    }

    /// Après la pop de félicitations : recharge de la home, nouvel appel au moteur de suggestions (le back a pu retirer le
    /// parcours entre-temps) et retour en haut de la liste.
    private func refreshHomeAfterCelebration() {
        initHome()
        suggestionCoordinator.journeyRemovedOnServer()
        if ui_table_view.numberOfRows(inSection: 0) > 0 {
            ui_table_view.scrollToRow(at: IndexPath(row: 0, section: 0), at: .top, animated: true)
        }
        // Le résumé rechargé reconstruit la liste : on remonte aussi une fois celle-ci à jour.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            guard let self = self, self.ui_table_view.numberOfRows(inSection: 0) > 0 else { return }
            self.ui_table_view.scrollToRow(at: IndexPath(row: 0, section: 0), at: .top, animated: true)
            self.suggestionCoordinator.journeyRemovedOnServer()
        }
    }

    func showLanguageSelector() {
        let sb = UIStoryboard.init(name: StoryboardName.profileParams, bundle: nil)
        if let vc = sb.instantiateViewController(withIdentifier: "language") as? ProfileLanguageChooseViewController {
            vc.delegate = self
            vc.fromSettings = true
            vc.modalPresentationStyle = .fullScreen
            AppState.getTopViewController()?.present(vc, animated: true, completion: nil)
        }
    }

    func showNotificationSettings() {
        let sb = UIStoryboard.init(name: StoryboardName.profileParams, bundle: nil)
        let vc = sb.instantiateViewController(withIdentifier: "paramsNotifsVC")
        vc.modalPresentationStyle = .fullScreen
        AppState.getTopViewController()?.present(vc, animated: true, completion: nil)
    }

    func showHelp() {
        let sb = UIStoryboard.init(name: StoryboardName.profileParams, bundle: nil)
        let vc = sb.instantiateViewController(withIdentifier: "paramsHelpVC")
        vc.modalPresentationStyle = .fullScreen
        AppState.getTopViewController()?.present(vc, animated: true, completion: nil)
    }

    func showBlockedContacts() {
        let sb = UIStoryboard.init(name: StoryboardName.profileParams, bundle: nil)
        let vc = sb.instantiateViewController(withIdentifier: "editBlockedVC")
        vc.modalPresentationStyle = .fullScreen
        AppState.getTopViewController()?.present(vc, animated: true, completion: nil)
    }

    func openFeedbackUrl() {
        if let url = URL(string: MENU_SUGGEST_URL) {
            WebLinkManager.openUrlInApp(url: url, presenterViewController: AppState.getTopViewController())
        }
    }

    func shareApp() {
        let textShare = String(format: "menu_info_text_share".localized, ENTOURAGE_BITLY_LINK)
        let vc = UIActivityViewController(activityItems: [textShare], applicationActivities: nil)
        vc.modalPresentationStyle = .fullScreen
        AppState.getTopViewController()?.present(vc, animated: true, completion: nil)
    }

    func showPasswordChange() {
        let sb = UIStoryboard.init(name: StoryboardName.profileParams, bundle: nil)
        let vc = sb.instantiateViewController(withIdentifier: "editpwdNav")
        vc.modalPresentationStyle = .fullScreen
        AppState.getTopViewController()?.present(vc, animated: true, completion: nil)
    }

    func showLogoutAlert() {
        let customAlert = MJAlertController()
        let buttonAccept = MJAlertButtonType(title: "params_logout_pop_logout".localized, titleStyle: ApplicationTheme.getFontCourantBoldBlanc(), bgColor: .appOrange, cornerRadius: -1)
        let buttonCancel = MJAlertButtonType(title: "params_logout_pop_cancel".localized, titleStyle: ApplicationTheme.getFontCourantBoldBlanc(), bgColor: .appOrangeLight, cornerRadius: -1)
        customAlert.configureAlert(alertTitle: "params_logout_pop_title".localized, message: "params_logout_pop_message".localized, buttonrightType: buttonAccept, buttonLeftType: buttonCancel, titleStyle: ApplicationTheme.getFontCourantBoldOrange(), messageStyle: ApplicationTheme.getFontCourantRegularNoir(), mainviewBGColor: .white, mainviewRadius: 35)
        customAlert.alertTagName = .Logout
        customAlert.delegate = self
        customAlert.show()
    }

    func showDeleteAccountAlert() {
        let customAlert = MJAlertController()
        let buttonAccept = MJAlertButtonType(title: "params_suppress_pop_suppress".localized, titleStyle: ApplicationTheme.getFontCourantBoldBlanc(), bgColor: .appOrange, cornerRadius: -1)
        let buttonCancel = MJAlertButtonType(title: "params_suppress_pop_cancel".localized, titleStyle: ApplicationTheme.getFontCourantBoldBlanc(), bgColor: .appOrangeLight, cornerRadius: -1)
        customAlert.configureAlert(alertTitle: "params_suppress_pop_title".localized, message: "params_suppress_pop_message".localized, buttonrightType: buttonAccept, buttonLeftType: buttonCancel, titleStyle: ApplicationTheme.getFontCourantBoldOrange(), messageStyle: ApplicationTheme.getFontCourantRegularNoir(), mainviewBGColor: .white, mainviewRadius: 35)
        customAlert.alertTagName = .Suppress
        customAlert.delegate = self
        customAlert.show()
    }
}

class AppManager {
    static let shared = AppManager()
    var isContributionPreference: Bool = false
    private init() {}
}

extension HomeMainViewController {
    func presentOnboardingMode2IfNeeded() {
            let initialCoordinate: CLLocationCoordinate2D? = nil
            let initialLabel: String? = nil
            let initialRadiusKm = 20

            presentZoneChoiceSwiftUI(
                initialCoordinate: initialCoordinate,
                initialLabel: initialLabel,
                initialRadiusKm: initialRadiusKm,
                onConfirm: { [weak self] result in
                    self?.dismiss(animated: true)
                },
                onCancel: { [weak self] in
                    self?.dismiss(animated: true)
                }
            )
        }
}

//Extension for filling mission infiormation in profile
extension HomeMainViewController {
    
    private struct ZonePrefill {
        let coordinate: CLLocationCoordinate2D?
        let label: String?
        let radiusKm: Int
    }
    
    private var appDelegate: AppDelegate? {
        UIApplication.shared.delegate as? AppDelegate
    }
    
    private func logEntryGating(_ message: String) {
        print("[HomeEntryGating] \(message)")
    }
    
    private func describeUserForGating(_ user: User) -> String {
        let goal = (user.goal ?? "").trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        let hasRole = !goal.isEmpty
        
        let hasZone = (user.addressPrimary != nil)
        let addrLabel = user.addressPrimary?.displayAddress ?? "nil"
        let lat = user.addressPrimary?.latitude
        let lon = user.addressPrimary?.longitude
        
        let latStr = lat != nil ? String(lat!) : "nil"
        let lonStr = lon != nil ? String(lon!) : "nil"
        
        let radius = user.radiusDistance ?? -1
        let interestsCount = user.interests?.count ?? 0
        let involvementsCount = user.involvements?.count ?? 0
        let concernsCount = user.concerns?.count ?? 0
        
        return "uuid=\(user.uuid ?? "nil") sid=\(user.sid) goal='\(goal)' hasRole=\(hasRole) hasZone=\(hasZone) addr='\(addrLabel)' lat=\(latStr) lon=\(lonStr) radius=\(radius) interests=\(interestsCount) involvements=\(involvementsCount) concerns=\(concernsCount)"
    }
    
    private func makeZonePrefillFromCurrentUser() -> ZonePrefill {
        guard let user = UserDefaults.currentUser else {
            return ZonePrefill(coordinate: nil, label: nil, radiusKm: 20)
        }
        
        let radius = max(1, user.radiusDistance ?? 20)
        
        var coord: CLLocationCoordinate2D? = nil
        var label: String? = nil
        
        if let addr = user.addressPrimary {
            if let lat = addr.latitude, let lon = addr.longitude {
                coord = CLLocationCoordinate2D(latitude: lat, longitude: lon)
            }
            if let l = addr.displayAddress, !l.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines).isEmpty {
                label = l
            }
        }
        
        return ZonePrefill(coordinate: coord, label: label, radiusKm: radius)
    }
    
    private func userHasRole(_ user: User) -> Bool {
        let g = (user.goal ?? "").trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
        return !g.isEmpty
    }
    
    private func userHasZone(_ user: User) -> Bool {
        user.addressPrimary != nil
    }
    
    private func userNeedsEnhancedOnboarding(_ user: User) -> Bool {
        let interestsEmpty = (user.interests?.isEmpty ?? true)
        let involvementsEmpty = (user.involvements?.isEmpty ?? true)
        let concernsEmpty = (user.concerns?.isEmpty ?? true)
        return interestsEmpty || involvementsEmpty || concernsEmpty
    }
    
    private func hasLaunchedEnhancedOnboarding() -> Bool {
        UserDefaults.standard.bool(forKey: "hasLaunchedEnhancedOnboarding")
    }
    
    private func markEnhancedOnboardingLaunched() {
        UserDefaults.standard.set(true, forKey: "hasLaunchedEnhancedOnboarding")
    }
    
    private func presentPhase3Onboarding() {
        let sb = UIStoryboard(name: StoryboardName.onboarding, bundle: nil)
        if let onboardingStart = sb.instantiateViewController(withIdentifier: "onboardingStart") as? OnboardingStartViewController {
            onboardingStart.currentPhasePosition = 3
            onboardingStart.shouldLaunchThird = true
            if let u = UserDefaults.currentUser {
                onboardingStart.temporaryUser = u
            }
            onboardingStart.modalPresentationStyle = .fullScreen
            if presentedViewController != nil {
                dismiss(animated: false)
            }
            if let window = UIApplication.shared.windows.first {
                window.rootViewController = onboardingStart
                window.makeKeyAndVisible()
            } else {
                present(onboardingStart, animated: true)
            }
        } else {
            let fallback = sb.instantiateViewController(withIdentifier: "onboardingStart")
            fallback.modalPresentationStyle = .fullScreen
            if presentedViewController != nil {
                dismiss(animated: false)
            }
            if let window = UIApplication.shared.windows.first {
                window.rootViewController = fallback
                window.makeKeyAndVisible()
            } else {
                present(fallback, animated: true)
            }
        }
    }
    
    private func presentZoneChoice(prefill: ZonePrefill) {
        presentZoneChoiceSwiftUI(
            initialCoordinate: prefill.coordinate,
            initialLabel: prefill.label,
            initialRadiusKm: prefill.radiusKm,
            nextStep: .onboardingEnd,
            onConfirm: { [weak self] result in
                self?.logEntryGating("ZoneChoice confirm label='\(result.label ?? "nil")' coord=\(result.coordinate.map { "\($0.latitude),\($0.longitude)" } ?? "nil") radius=\(result.radiusKm)")
            },
            onCancel: { [weak self] in
                self?.logEntryGating("ZoneChoice cancel")
            }
        )
    }
    
    private func presentEnhancedOnboardingIntro() {
        let sb = UIStoryboard(name: "EnhancedOnboarding", bundle: nil)
        if let intro = sb.instantiateViewController(withIdentifier: "enhancedOnboardingIntro") as? EnhancedOnboardingIntro {
            if let _ = UserDefaults.currentUser?.partner {
                intro.isAssociationGoal = true
            }
            intro.modalPresentationStyle = .fullScreen
            if presentedViewController != nil {
                dismiss(animated: false)
            }
            present(intro, animated: true)
        } else {
            let fallback = sb.instantiateViewController(withIdentifier: "enhancedOnboardingIntro")
            fallback.modalPresentationStyle = .fullScreen
            if presentedViewController != nil {
                dismiss(animated: false)
            }
            present(fallback, animated: true)
        }
    }
    
    private func shouldSkipBecauseAlreadyPresentedThisSession() -> Bool {
        guard let ad = appDelegate else { return false }
        if ad.homeEntryGatingDidPresentCriticalThisSession { return true }
        if ad.homeEntryGatingDidPresentNotifThisSession { return true }
        if ad.homeEntryGatingDidPresentEnhancedThisSession { return true }
        return false
    }
    
    func runHomeEntryGatingIfNeeded() {
        print("[HomeEntryGating] runHomeEntryGatingIfNeeded() called. hasRunEntryGating=\(hasRunEntryGating)")
        
        // SECURITE ANTI-CRASH: Empêche l'affichage d'une modale si une est déjà en cours
        guard presentedViewController == nil else {
            print("[HomeEntryGating] SKIP: A view controller is already being presented.")
            return
        }

        // Un retour d'onboarding est en attente (handleEnhancedOnboardingReturn, appelé plus tard
        // une fois loadMetadatas() terminé) : ne pas lui voler le slot de présentation avec un
        // popup de gating (notif, zone, re-onboarding...), sinon la présentation de l'action à
        // créer est silencieusement avalée par UIKit (EN-9530).
        guard !EnhancedOnboardingConfiguration.shared.isFromOnboardingFromNormalWay else {
            print("[HomeEntryGating] SKIP: onboarding return pending, deferring to handleEnhancedOnboardingReturn()")
            return
        }

        guard !hasRunEntryGating else {
            print("[HomeEntryGating] SKIP: already ran for this Home instance")
            return
        }
        hasRunEntryGating = true
        
        if let ad = UIApplication.shared.delegate as? AppDelegate {
            if ad.homeEntryGatingDidPresentCriticalThisSession ||
                ad.homeEntryGatingDidPresentNotifThisSession ||
                ad.homeEntryGatingDidPresentEnhancedThisSession {
                print("[HomeEntryGating] SKIP: already presented something this session via AppDelegate")
                return
            }
        }
        
        guard let user = UserDefaults.currentUser else {
            print("[HomeEntryGating] STOP: UserDefaults.currentUser is nil")
            return
        }
        
        let prefill = makeZonePrefillFromCurrentUser()
        let missingRole = !userHasRole(user)
        let missingZone = !userHasZone(user)
        
        if missingRole || missingZone {
            if missingRole {
                print("[HomeEntryGating] DECISION: missing role/goal -> presentPhase3Onboarding()")
                if let ad = UIApplication.shared.delegate as? AppDelegate {
                    ad.homeEntryGatingDidPresentCriticalThisSession = true
                }
                presentPhase3Onboarding()
                return
            }
            
            if missingZone {
                print("[HomeEntryGating] DECISION: missing zone -> presentZoneChoice(prefill:)")
                if let ad = UIApplication.shared.delegate as? AppDelegate {
                    ad.homeEntryGatingDidPresentCriticalThisSession = true
                }
                presentZoneChoice(prefill: prefill)
                return
            }
        }
        
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            guard let self = self else { return }
            DispatchQueue.main.async {
                
                // SECURITE ANTI-CRASH de la closure async
                guard self.presentedViewController == nil else { return }
                
                if let ad = UIApplication.shared.delegate as? AppDelegate {
                    if ad.homeEntryGatingDidPresentCriticalThisSession ||
                        ad.homeEntryGatingDidPresentNotifThisSession ||
                        ad.homeEntryGatingDidPresentEnhancedThisSession {
                        return
                    }
                }
                
                if settings.authorizationStatus != .authorized && settings.authorizationStatus != .provisional {
                    let notifPopupAlreadyShown = UserDefaults.standard.bool(forKey: "hasPresentedNotificationDemand")
                    
                    if !notifPopupAlreadyShown {
                        print("[HomeEntryGating] DECISION: notif not allowed & never shown -> presentNotificationDemandViewController()")
                        UserDefaults.standard.set(true, forKey: "hasPresentedNotificationDemand")
                        UserDefaults.standard.synchronize()
                        
                        if let ad = UIApplication.shared.delegate as? AppDelegate {
                            ad.homeEntryGatingDidPresentNotifThisSession = true
                        }
                        self.presentNotificationDemandViewController()
                        return
                    } else {
                        print("[HomeEntryGating] SKIP: Notification demand already presented historically (Cookie found).")
                    }
                }
                
                let needsEO = self.userNeedsEnhancedOnboarding(user)
                let hasEO = self.hasLaunchedEnhancedOnboarding()
                
                if !hasEO && needsEO {
                    print("[HomeEntryGating] DECISION: launch enhanced onboarding -> presentEnhancedOnboardingIntro()")
                    if let ad = UIApplication.shared.delegate as? AppDelegate {
                        ad.homeEntryGatingDidPresentEnhancedThisSession = true
                    }
                    self.markEnhancedOnboardingLaunched()
                    self.presentEnhancedOnboardingIntro()
                    return
                }
                print("[HomeEntryGating] DECISION: nothing to do")
            }
        }
    }
}

// MARK: - HomeActionHCCDelegate
extension HomeMainViewController: HomeActionHCCDelegate {
    func goToMyActionHomeCell(action: Action) {
        if isContributionPreference {
            AnalyticsLoggerManager.logEvent(name: Action_Home_Contrib_Detail)
            self.showAction(actionId: action.id, isContrib: true, action: action)
        } else {
            AnalyticsLoggerManager.logEvent(name: Action_Home_Demand_Detail)
            self.showAction(actionId: action.id, isContrib: false, action: action)
        }
    }
}

// MARK: - UIPopoverPresentationControllerDelegate
extension HomeMainViewController {
    func adaptivePresentationStyle(for controller: UIPresentationController) -> UIModalPresentationStyle {
        return .none
    }
    
    func popoverPresentationControllerDidDismissPopover(_ popoverPresentationController: UIPopoverPresentationController) {
        // Handle popover dismissal if needed
    }
}
