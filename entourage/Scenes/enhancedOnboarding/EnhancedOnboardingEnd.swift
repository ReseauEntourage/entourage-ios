//
//  EnhancedOnboardingEnd.swift
//  entourage
//
//  Created by Clement entourage on 24/05/2024.
//

import Foundation
import UIKit
import Lottie
import MapKit

class EnhancedOnboardingEnd:UIViewController{
    
    //Outlet
    @IBOutlet weak var ui_lottiview: LottieAnimationView!
    @IBOutlet weak var ui_title_label: UILabel!
    @IBOutlet weak var ui_subtitle_label: UILabel!
    @IBOutlet weak var ui_btn_go_event: UIButton!
    @IBOutlet weak var ui_btn_remind_later: UIButton!


    //Variable
    let interests: [String]? = nil
    let concerns: [String]? = nil
    let involvements: [String]? = nil
    var currentFilter = EventActionLocationFilters()
    var haveEvents = false
    var selectedAddress: String = ""
    var selectedRadius: Float = 0
    var selectedCoordinate: CLLocationCoordinate2D?
    var showRemindLater = false
    var events = [Event]()
    private var eventsLoader: OnboardingEventsLoader?
    private var eventsStack: UIStackView?
    
    override func viewDidLoad() {
        self.view.isHidden = true
        let starAnimation = LottieAnimation.named("congrats_animation")
        ui_lottiview.animation = starAnimation
        ui_lottiview.loopMode = .loop
        ui_lottiview.play()
        ui_title_label.text = "enhanced_onboarding_end_title".localized
        ui_subtitle_label.text = "enhanced_onboarding_end_subtitle".localized
        configureUserLocationAndRadius()
        configureOrangeButton(ui_btn_go_event, withTitle: "enhanced_onboarding_button_title_event".localized)
        ui_btn_go_event.addTarget(self, action: #selector(onEventClick), for: .touchUpInside)
        ui_btn_remind_later.isHidden = true
        ui_btn_remind_later.addTarget(self, action: #selector(onRemindLaterClick), for: .touchUpInside)
        
        AnalyticsLoggerManager.logEvent(name: onboarding_end_view)
        if EnhancedOnboardingConfiguration.shared.preference != "contribution" {
            loadEvents()
        } else {
            self.configureOnboardingEndView()
        }
    }
    
    /// Chargement en trois temps (intérêts, puis toute la zone, puis aucun) ; les pages suivantes arrivent en arrière-plan.
    private func loadEvents() {
        let config = EnhancedOnboardingConfiguration.shared
        let loader = OnboardingEventsLoader { [weak self] page, interests, completion in
            guard let self = self else { return }
            EventService.getSuggestFilteredEvents(
                currentPage: page,
                per: OnboardingEventsLoader.pageSize,
                radius: self.selectedRadius,
                latitude: Float(self.selectedCoordinate?.latitude ?? 0.0),
                longitude: Float(self.selectedCoordinate?.longitude ?? 0.0),
                selectedItem: interests
            ) { events, _ in completion(events) }
        }
        eventsLoader = loader
        loader.load(interests: config.numberOfFilterForEvent.sorted(), onFirstPage: { [weak self] events, filteredByInterests in
            guard let self = self else { return }
            // Repli sans filtre : l'onglet Événements ne doit pas s'ouvrir pré-filtré sur des intérêts sans résultat.
            if !filteredByInterests { config.numberOfFilterForEvent = [] }
            self.events = events
            self.haveEvents = !events.isEmpty
            self.configureOnboardingEndView()
        }, onNextPage: { [weak self] events in
            self?.events.append(contentsOf: events)
            self?.addEventRows(events)
        })
    }
    
    override func viewDidAppear(_ animated: Bool) {
        
    }
    func configureUserLocationAndRadius() {
        if let user = UserDefaults.currentUser {
            self.selectedRadius = Float(user.radiusDistance ?? 40)
            self.selectedCoordinate = CLLocationCoordinate2D(latitude: user.addressPrimary?.latitude ?? 0, longitude: user.addressPrimary?.longitude ?? 0)
            self.selectedAddress = user.addressPrimary?.displayAddress ?? ""
        }
    }
    
    /// Tap sur une card : la fiche de l'événement s'ouvre par-dessus l'écran de fin, qui reste en place.
    /// L'onboarding ne se ferme que par le bouton principal ou « Plus tard ».
    private func onEventCardClick(_ event: EntourageEvent) {
        guard let navVc = UIStoryboard(name: StoryboardName.event, bundle: nil).instantiateViewController(withIdentifier: "eventDetailNav") as? UINavigationController,
              let vc = navVc.topViewController as? EventDetailFeedViewController else {
            onEventClick()
            return
        }
        vc.eventId = event.uid
        vc.event = event
        vc.isAfterCreation = false
        navVc.modalPresentationStyle = .fullScreen
        present(navVc, animated: true)
    }

    @objc func onEventClick(){
        AnalyticsLoggerManager.logEvent(name: onboarding_end_browse_events_clic)
        let eventFirebase = "onboarding_end_congrats_clic_on" + (OnboardingEndChoicesManager.shared.categoryForButton ?? "")
        AnalyticsLoggerManager.logEvent(name: eventFirebase)
        let config = EnhancedOnboardingConfiguration.shared
        config.isFromOnboardingFromNormalWay = true
        AppState.navigateToMainApp()


    }

    @objc func onRemindLaterClick(){
        AnalyticsLoggerManager.logEvent(name: onboarding_end_remind_later_clic)
        // On ferme l'onboarding sans déclencher le CTA (création de demande/contribution).
        OnboardingEndChoicesManager.shared.categoryForButton = ""
        let config = EnhancedOnboardingConfiguration.shared
        config.isFromOnboardingFromNormalWay = false
        AppState.navigateToMainApp()
    }
    
    func configureOnboardingEndView() {
         let choicesManager = OnboardingEndChoicesManager.shared
         var titleKey = "enhanced_onboarding_end_title"
         var subtitleKey = "enhanced_onboarding_end_subtitle"
         var buttonTitleKey = "enhanced_onboarding_button_title_event"
         
         // Être-entouré/préca solicite une demande ; riverain donne une contribution : wording et destination diffèrent.
         let isPreca = EnhancedOnboardingConfiguration.shared.preference == "contribution"
         let category = OnboardingEndScreenResolver.resolve(involvements: choicesManager.involvements, isPreca: isPreca, haveEvents: haveEvents)
         switch category {
         case .bothActions:
             titleKey = isPreca ? "onboarding_start_action_title_preca" : "onboarding_start_action_title"
             subtitleKey = isPreca ? "onboarding_start_action_content_preca" : "onboarding_start_action_content"
             buttonTitleKey = isPreca ? "onboarding_start_action_button_preca" : "onboarding_start_action_button"
             OnboardingEndChoicesManager.shared.categoryForButton = "both_actions"
             OnboardingEndChoicesManager.shared.isContribForBothActions = !isPreca
             showRemindLater = isPreca
         case .event:
             titleKey = "onboarding_experience_event_title"
             subtitleKey = "onboarding_experience_event_content"
             buttonTitleKey = "onboarding_experience_event_button"
             OnboardingEndChoicesManager.shared.categoryForButton = "event"
             showRemindLater = true
         case .noEvent:
             titleKey = "onboarding_no_event_title"
             subtitleKey = "onboarding_no_event_content"
             buttonTitleKey = "onboarding_no_event_button"
             OnboardingEndChoicesManager.shared.categoryForButton = "no_event"
         case .resources:
             titleKey = "onboarding_experience_resource_title"
             subtitleKey = "onboarding_experience_resource_content"
             buttonTitleKey = "onboarding_experience_resource_button"
             OnboardingEndChoicesManager.shared.categoryForButton = "resources"
         case .neighborhoods:
             titleKey = "onboarding_ready_action_title"
             subtitleKey = "onboarding_ready_action_content"
             buttonTitleKey = "onboarding_ready_action_button"
             OnboardingEndChoicesManager.shared.categoryForButton = "neighborhoods"
         case nil:
             break
         }
         // Affectation des valeurs localisées aux labels et boutons
         ui_title_label.text = titleKey.localized
         ui_subtitle_label.text = subtitleKey.localized
         configureOrangeButton(ui_btn_go_event, withTitle: buttonTitleKey.localized)
         ui_btn_remind_later.isHidden = !showRemindLater
         if showRemindLater {
             configureLinkButton(ui_btn_remind_later, withTitle: "onboarding_start_action_remind_later".localized)
         }
        let config = EnhancedOnboardingConfiguration.shared
        if config.isOnboardingFromSetting{
            config.isOnboardingFromSetting = false
            configureOrangeButton(ui_btn_go_event, withTitle: "button_title_for_re_onboarding_end".localized)
            OnboardingEndChoicesManager.shared.categoryForButton = ""
        } else if category == .event {
            showOutingsContent()
        }
        self.view.isHidden = false
     }
    
    /// Écran « événements » : illustration statique + badge, titre, description et une mini-card par événement (EN-9894).
    private func showOutingsContent() {
        guard eventsStack == nil, let buttonsContainer = ui_btn_go_event.superview else { return }
        ui_lottiview.stop()
        ui_lottiview.isHidden = true
        ui_title_label.isHidden = true
        ui_subtitle_label.isHidden = true
        
        // Photo en WebP, stockée dans un data set (le catalogue d'images n'accepte pas le WebP) ; iOS 14+ le décode.
        let photo = NSDataAsset(name: "onboarding_outings_end").flatMap { UIImage(data: $0.data) }
        let illustration = UIImageView(image: photo)
        illustration.contentMode = .scaleAspectFill
        illustration.clipsToBounds = true
        illustration.layer.cornerRadius = 20
        illustration.isAccessibilityElement = false
        illustration.translatesAutoresizingMaskIntoConstraints = false
        
        let badgeLabel = UILabel()
        badgeLabel.text = "onboarding_outings_end_badge".localized
        badgeLabel.font = ApplicationTheme.getFontNunitoBold(size: 12)
        badgeLabel.textColor = UIColor(hexString: "#B35A00")
        badgeLabel.translatesAutoresizingMaskIntoConstraints = false
        let badge = UIView()
        badge.backgroundColor = UIColor.white.withAlphaComponent(0.92)
        badge.layer.cornerRadius = 14
        badge.translatesAutoresizingMaskIntoConstraints = false
        badge.addSubview(badgeLabel)
        illustration.addSubview(badge)
        let illustrationContainer = UIView()
        illustrationContainer.addSubview(illustration)
        NSLayoutConstraint.activate([
            illustration.topAnchor.constraint(equalTo: illustrationContainer.topAnchor),
            illustration.bottomAnchor.constraint(equalTo: illustrationContainer.bottomAnchor),
            illustration.leadingAnchor.constraint(equalTo: illustrationContainer.leadingAnchor),
            illustration.trailingAnchor.constraint(equalTo: illustrationContainer.trailingAnchor),
            illustration.heightAnchor.constraint(equalToConstant: 220),
            badge.leadingAnchor.constraint(equalTo: illustration.leadingAnchor, constant: 12),
            badge.bottomAnchor.constraint(equalTo: illustration.bottomAnchor, constant: -12),
            badge.trailingAnchor.constraint(lessThanOrEqualTo: illustration.trailingAnchor, constant: -12),
            badgeLabel.topAnchor.constraint(equalTo: badge.topAnchor, constant: 6),
            badgeLabel.bottomAnchor.constraint(equalTo: badge.bottomAnchor, constant: -6),
            badgeLabel.leadingAnchor.constraint(equalTo: badge.leadingAnchor, constant: 12),
            badgeLabel.trailingAnchor.constraint(equalTo: badge.trailingAnchor, constant: -12)
        ])
        badge.isAccessibilityElement = true
        badge.accessibilityLabel = badgeLabel.text
        badge.accessibilityIdentifier = "onboarding_outings_end_badge"
        
        let title = UILabel()
        title.text = ui_title_label.text
        title.font = UIFontMetrics(forTextStyle: .title2).scaledFont(for: ApplicationTheme.getFontQuickSandBold(size: 21))
        title.adjustsFontForContentSizeCategory = true
        title.numberOfLines = 0
        title.accessibilityTraits = .header
        title.accessibilityIdentifier = "onboarding_outings_end_title"
        
        let subtitle = UILabel()
        subtitle.text = ui_subtitle_label.text
        subtitle.font = UIFontMetrics(forTextStyle: .body).scaledFont(for: ApplicationTheme.getFontNunitoRegular(size: 15))
        subtitle.adjustsFontForContentSizeCategory = true
        subtitle.numberOfLines = 0
        
        let rows = UIStackView()
        rows.axis = .vertical
        rows.spacing = 9
        eventsStack = rows
        
        let content = UIStackView(arrangedSubviews: [illustrationContainer, title, subtitle, rows])
        content.axis = .vertical
        content.spacing = 12
        content.setCustomSpacing(16, after: illustrationContainer)
        content.setCustomSpacing(16, after: subtitle)
        content.translatesAutoresizingMaskIntoConstraints = false
        
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(content)
        view.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: buttonsContainer.topAnchor),
            content.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 16),
            content.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -16),
            content.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 20),
            content.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -20),
            scroll.contentLayoutGuide.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: -20),
            scroll.contentLayoutGuide.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: 20)
        ])
        addEventRows(events)
    }
    
    private func addEventRows(_ newEvents: [Event]) {
        guard let rows = eventsStack else { return }
        for event in newEvents {
            let row = OnboardingEventRowView(event: event)
            row.addAction(UIAction { [weak self] _ in self?.onEventCardClick(event) }, for: .touchUpInside)
            rows.addArrangedSubview(row)
        }
    }
     

    
    
    func configureOrangeButton(_ button: UIButton, withTitle title: String) {
        button.setTitle(title, for: .normal)
        button.backgroundColor = UIColor.appOrange
        button.setTitleColor(.white, for: .normal)
        button.layer.cornerRadius = 25
        button.titleLabel?.font = ApplicationTheme.getFontQuickSandBold(size: 14)
        button.clipsToBounds = true
    }

    func configureWhiteButton(_ button: UIButton, withTitle title: String) {
        button.setTitle(title, for: .normal)
        button.backgroundColor = .white
        button.setTitleColor(.black, for: .normal)
        button.layer.borderColor = UIColor.appOrange.cgColor
        button.layer.borderWidth = 1
        button.titleLabel?.font = ApplicationTheme.getFontQuickSandBold(size: 14)
        button.clipsToBounds = true
    }

    func configureLinkButton(_ button: UIButton, withTitle title: String) {
        button.setTitle(title, for: .normal)
        button.backgroundColor = .clear
        button.setTitleColor(UIColor.appOrange, for: .normal)
        button.titleLabel?.font = ApplicationTheme.getFontNunitoRegular(size: 14)
    }
    
    func presentViewControllerWithAnimation(identifier: String) {
            let storyboard = UIStoryboard(name: "EnhancedViewController", bundle: nil)
            if let viewController = storyboard.instantiateViewController(withIdentifier: identifier) as? UIViewController {
                viewController.modalPresentationStyle = .fullScreen
                viewController.modalTransitionStyle = .coverVertical
                present(viewController, animated: true, completion: nil)
            }
        }
}


/// Écran de fin d'onboarding à afficher ; `rawValue` = valeur de `OnboardingEndChoicesManager.categoryForButton`.
enum OnboardingEndCategory: String {
    case bothActions = "both_actions"
    case event
    case noEvent = "no_event"
    case resources
    case neighborhoods
}

/// Choix de l'écran de fin selon les involvements sélectionnés (EN-9896).
/// Riverain : outings > both_actions > resources > neighborhoods. Précaire : ordre historique (both_actions d'abord).
enum OnboardingEndScreenResolver {
    static func resolve(involvements: [String]?, isPreca: Bool, haveEvents: Bool) -> OnboardingEndCategory? {
        guard let involvements = involvements else { return nil }
        let priority = isPreca
            ? ["both_actions", "outings", "resources", "neighborhoods"]
            : ["outings", "both_actions", "resources", "neighborhoods"]
        guard let first = priority.first(where: { involvements.contains($0) }) else { return nil }
        switch first {
        case "both_actions": return .bothActions
        case "outings": return haveEvents ? .event : .noEvent
        case "resources": return .resources
        default: return .neighborhoods
        }
    }
}

class OnboardingEndChoicesManager {
    
    // Singleton partagé
    static let shared = OnboardingEndChoicesManager()
    
    // Variables pour stocker les choix utilisateur
    var interests: [String]?
    var concerns: [String]?
    var involvements: [String]?
    var categoryForButton:String?
    var isContribForBothActions: Bool = true

    // Initialiseur privé pour empêcher les autres d'instancier ce singleton
    private init() {
        // Initialisation des variables si nécessaire
        self.interests = nil
        self.concerns = nil
        self.involvements = nil
    }
    
    // Méthode pour mettre à jour les choix utilisateur
    func updateChoices(interests: [String]?, concerns: [String]?, involvements: [String]?) {
        self.interests = interests
        self.concerns = concerns
        self.involvements = involvements
    }
}
