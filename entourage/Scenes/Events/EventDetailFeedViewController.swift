//
//  EventDetailFeedViewController.swift
//  entourage
//
//  Created by Jerome on 08/07/2022.
//
//  Hôte UIKit mince de la page d'un événement (change improve-event-journey) : la page elle-même est
//  `EventDetailView` (SwiftUI). Ce contrôleur garde ce que SwiftUI ne remplace pas : chargement par les
//  services à callbacks, navigation, alertes (MJAlertController), agenda (EventKit) et feuilles.
//

import UIKit
import SwiftUI
import SVProgressHUD
import EventKit
import EventKitUI

class EventDetailFeedViewController: UIViewController {

    var eventId: Int = 0
    var hashedEventId: String = ""
    var event: Event? = nil
    var isUserAmbassador = false

    /// Conservé pour les appelants (ouverture après création) ; la page n'en dépend plus.
    var isAfterCreation = false

    /// Indique si l’écran doit s’ouvrir directement sur la création de post
    var isShowCreatePost = false

    /// Pour détecter si l’on doit ouvrir automatiquement le calendrier
    var shouldOpenNativeAgenda = false

    // Stocke la liste des utilisateurs participants
    var users: [UserLightNeighborhood] = []

    private let model = EventDetailViewModel()
    private var hostingController: UIHostingController<EventDetailView>?

    /// Toast « Votre inscription a été annulée. » (EN-9897) : affiché à la place du bandeau pendant 5 s.
    private var unregisterToastDismissWorkItem: DispatchWorkItem?
    private let unregisterToastDuration: TimeInterval = 5

    override func viewDidLoad() {
        NotificationCenter.default.addObserver(self, selector: #selector(refreshEvent), name: NSNotification.Name(rawValue: "RefreshEventDetail"), object: nil)
        // « Réessayer » sur la feuille d'erreur standard : on relance le chargement tant que la page n'a pas d'événement.
        NotificationCenter.default.addObserver(self, selector: #selector(retryAfterAPIError), name: NSNotification.Name(kNotificationAPIErrorRetry), object: nil)
        super.viewDidLoad()

        view.backgroundColor = .white
        setupActions()
        setupHostedPage()

        // Tracking analytique
        AnalyticsLoggerManager.logEvent(name: Event_detail_main)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)

        // Si on doit ouvrir l’écran de création de post
        if isShowCreatePost {
            showCreatePost()
            isShowCreatePost = false
        }

        // Charger les infos côté serveur
        getEventDetail()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Page SwiftUI

    private func setupHostedPage() {
        let host = UIHostingController(rootView: EventDetailView(model: model))
        host.view.backgroundColor = .white
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        host.didMove(toParent: self)
        hostingController = host
    }

    private func setupActions() {
        model.actions = EventDetailActions(
            back: { [weak self] in self?.goBack() },
            share: { [weak self] in self?.share() },
            settings: { [weak self] in self?.showParams() },
            showMembers: { [weak self] in self?.showMembers() },
            showPlace: { [weak self] in self?.showPlace() },
            showDiscussion: { [weak self] in self?.showDiscussion() },
            primaryAction: { [weak self] in self?.button_join_leave_see() },
            unregister: { [weak self] in self?.unregister() },
            dismissToast: { [weak self] in self?.hideUnregisterToast() },
            writeToOrganizer: { [weak self] in self?.writeToOrganizer() },
            openSheet: { [weak self] sheetId in self?.openSheet(id: sheetId) },
            openURL: { [weak self] url in self?.showWebUrl(url: url) },
            refresh: { [weak self] in self?.updateEvent() }
        )
    }

    /// Pousse l'événement dans la page et recalcule le statut d'inscription.
    private func applyEvent(keepToast: Bool = true) {
        model.isEntourageEvent = isUserAmbassador
        model.event = event
        model.isLoading = false
        model.refreshRegistrationStatus(keepToast: keepToast)
    }

    // MARK: - Actions

    @objc private func refreshEvent() {
        updateEvent()
    }

    @objc private func retryAfterAPIError() {
        guard model.loadFailed, viewIfLoaded?.window != nil else { return }
        updateEvent()
    }

    @objc func updateEvent() {
        getEventDetail(hasToRefreshLists: true)
    }

    /// Quitter l’event (appel direct, ex. si organisateur)
    func sendLeaveGroup() {
        SVProgressHUD.show()
        EventService.leaveEvent(eventId: eventId, userId: UserDefaults.currentUser!.sid) { _, _ in
            SVProgressHUD.dismiss()
            // Après avoir quitté, on recharge l’événement
            self.getEventDetail(hasToRefreshLists: true)
        }
    }

    /// Désinscription depuis le bandeau « Vous êtes inscrit·e » (EN-9897).
    /// Succès : le bandeau disparaît et le bouton « Participer » revient. Échec : l'inscription est conservée.
    private func unregisterFromBanner() {
        guard let currentUserId = UserDefaults.currentUser?.sid else { return }
        SVProgressHUD.show()
        EventService.leaveEvent(eventId: eventId, userId: currentUserId) { [weak self] _, error in
            guard let self = self else { return }
            guard error == nil else {
                SVProgressHUD.showError(withStatus: "event_unregister_error".localized)
                return
            }
            self.event?.isMember = false
            self.isAfterCreation = false
            SVProgressHUD.dismiss()
            self.model.event = self.event
            self.model.registrationStatus = .cancelled
            NotificationCenter.default.post(name: NSNotification.Name(kNotificationEventsUpdate), object: nil)
            self.scheduleUnregisterToastDismissal()
            // Annonce polie : mise en file derrière ce que VoiceOver est en train de lire.
            let announcement = NSAttributedString(string: "event_unregister_success_toast".localized,
                                                  attributes: [.accessibilitySpeechQueueAnnouncement: true])
            UIAccessibility.post(notification: .announcement, argument: announcement)
        }
    }

    private func scheduleUnregisterToastDismissal() {
        unregisterToastDismissWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in self?.hideUnregisterToast() }
        unregisterToastDismissWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + unregisterToastDuration, execute: workItem)
    }

    /// Retire le toast (fermeture manuelle, fin des 5 s ou ré-inscription).
    private func hideUnregisterToast() {
        unregisterToastDismissWorkItem?.cancel()
        unregisterToastDismissWorkItem = nil
        if model.registrationStatus == .cancelled { model.registrationStatus = .hidden }
    }

    // MARK: - Récupération Event

    @objc func getEventDetail(hasToRefreshLists: Bool = false) {
        var _eventId = ""
        if eventId != 0 {
            _eventId = String(eventId)
        } else if !hashedEventId.isEmpty {
            _eventId = hashedEventId
        }

        SVProgressHUD.show()
        EventService.getEventWithId(_eventId) { event, error in
            SVProgressHUD.dismiss()

            if let _ = error {
                // Premier chargement : écran d'erreur standard avec « Réessayer » (au lieu d'une page vide).
                // Rafraîchissement d'une page déjà affichée : on ferme l'écran, comme avant.
                if self.model.event == nil {
                    self.model.isLoading = false
                    self.model.loadFailed = true
                } else {
                    self.goBack()
                }
                return
            }
            self.model.loadFailed = false

            if event == nil {
                let alertController = UIAlertController(title: "Attention",
                                                        message: "Cet événement a été supprimé",
                                                        preferredStyle: .alert)
                let closeAction = UIAlertAction(title: "Fermer", style: .default, handler: nil)
                alertController.addAction(closeAction)
                self.present(alertController, animated: true, completion: nil)
                return
            }

            self.event = event
            AppSignableManager.shared.updateFromEvent(event: event!)
            self.eventId = event?.uid ?? 0
            // Doit être appelé après la résolution de eventId : en arrivant via un deeplink
            // (hashedEventId), eventId vaut encore 0 avant ce point, ce qui ferait échouer
            // l'appel outings/0/users (404).
            self.getEventMembers()

            self.applyEvent()

            // Ouvre l’agenda natif si besoin
            if self.shouldOpenNativeAgenda {
                self.shouldOpenNativeAgenda = false
                self.showAddCalendar()
            }

            // Notifie éventuellement d’autres écrans
            if hasToRefreshLists {
                NotificationCenter.default.post(name: NSNotification.Name(kNotificationEventsUpdate),
                                                object: nil)
            }
        }
    }

    func getEventMembers() {
        // Charge la liste des membres (participants) avec un nombre fixe d'utilisateurs
        EventService.getEventUsers(eventId: self.eventId, page: 1, per: 10) { users, _, _ in
            if let _users = users {
                self.users = _users
            }
        }
    }

    // MARK: - Joindre / Quitter (action manuelle)

    func addRemoveMember(isAdd: Bool) {
        if isAdd {
            // Ré-inscription : le toast « inscription annulée » n'a plus lieu d'être.
            hideUnregisterToast()
        }
        if !isAdd {
            // Met à jour localement lorsqu'on quitte (pour éviter un délai visible)
            event?.isMember = isAdd
            isAfterCreation = false
            applyEvent(keepToast: false)
        }

        SVProgressHUD.show()
        if isAdd {
            // On rejoint l’événement : l'écran de confirmation remplace l'ouverture de la conversation.
            EventService.joinEvent(eventId: eventId) { [weak self] _, error in
                SVProgressHUD.dismiss()
                guard let self = self else { return }
                if error != nil {
                    SVProgressHUD.showError(withStatus: "Une erreur est survenue")
                    return
                }
                self.event?.isMember = true
                self.applyEvent(keepToast: false)
                self.getEventDetail(hasToRefreshLists: true)
                self.presentJoinedConfirmation()
            }
        } else {
            // On quitte l’événement
            EventService.leaveEvent(eventId: eventId, userId: UserDefaults.currentUser!.sid) { _, _ in
                SVProgressHUD.dismiss()
                MessagingService.getDetailConversation(conversationId: self.event?.uuid_v2 ?? "") { conversation, error in
                    if let convId = conversation?.uid {
                        let sb = UIStoryboard.init(name: StoryboardName.messages, bundle: nil)
                        if let vc = sb.instantiateViewController(withIdentifier: "detailMessagesVC") as? ConversationDetailMessagesViewController {
                            vc.setupFromOtherVC(conversationId: convId, title: self.event?.title, isOneToOne: true, conversation: conversation, outingId: self.eventId)
                            vc.type = "outing"
                            self.present(vc, animated: true)
                        }
                    }
                }
            }
        }
    }

    /// Écran de confirmation après « Participer » (écran `S02-Inscription`) : message de bienvenue à envoyer ou « Plus tard ».
    private func presentJoinedConfirmation() {
        guard let event = event else { return }
        let user = UserDefaults.currentUser
        let joinedModel = EventJoinedModel(event: event, firstName: user?.firstname, gender: user?.gender)
        joinedModel.close = { [weak self] in
            self?.dismiss(animated: true)
        }
        joinedModel.addToCalendar = { [weak self] in
            self?.addToCalendar()
        }
        joinedModel.send = { [weak self] text, completion in
            guard let self = self else { completion(false); return }
            EventService.createPostMessage(eventId: self.eventId, message: text) { error in
                guard error == nil else { completion(false); return }
                completion(true)
                self.dismiss(animated: true) { self.showDiscussion() }
            }
        }
        let host = UIHostingController(rootView: EventJoinedView(model: joinedModel))
        host.modalPresentationStyle = .fullScreen
        present(host, animated: true)
    }

    func joinLeaveEvent() {
        guard let currentUserId = UserDefaults.currentUser?.sid else { return }

        // On empêche l’auteur de quitter son propre événement
        if event?.author?.uid == currentUserId {
            MessagingService.getDetailConversation(conversationId: self.event?.uuid_v2 ?? "") { conversation, error in
                if let convId = conversation?.uid {
                    let sb = UIStoryboard.init(name: StoryboardName.messages, bundle: nil)
                    if let vc = sb.instantiateViewController(withIdentifier: "detailMessagesVC") as? ConversationDetailMessagesViewController {
                        vc.setupFromOtherVC(conversationId: convId, title: self.event?.title, isOneToOne: true, conversation: conversation, outingId: self.eventId)
                        vc.type = "outing"
                        self.present(vc, animated: true)
                    }
                }
            }
            return
        }

        let alreadyMember = event?.members?.contains(where: { $0.uid == currentUserId }) ?? false

        // Événement complet : aucune nouvelle inscription (le bouton est déjà désactivé, ceci couvre les autres entrées).
        if !alreadyMember, let limit = event?.metadata?.place_limit, limit > 0,
           let count = event?.membersCount, count >= limit {
            return
        }

        if !alreadyMember && (event?.metadata?.hasPlaceLimit ?? false) {
            showLimitedPlacesModal()
        } else {
            addRemoveMember(isAdd: !alreadyMember)
        }
    }

    /// New content/flow for the "places limitées" registration modal (EN-9376/EN-9445).
    private func showLimitedPlacesModal() {
        let modal = EventLimitedPlacesModalViewController(
            onRequestPlace: { [weak self] in
                self?.dismiss(animated: true) {
                    self?.addRemoveMember(isAdd: true)
                }
            },
            onDecline: { [weak self] in
                self?.dismiss(animated: true)
            }
        )
        present(modal, animated: true)
    }

    // MARK: - Actions de la page

    private func showParams() {
        if let _event = event {
            if let navvc = UIStoryboard(name: StoryboardName.event, bundle: nil)
                .instantiateViewController(withIdentifier: "params_eventNav") as? UINavigationController,
               let vc = navvc.topViewController as? EventParamsViewController {
                AnalyticsLoggerManager.logEvent(name: Event_detail_action_param)
                vc.event = _event
                vc.delegate = self
                vc.modalPresentationStyle = .fullScreen
                present(navvc, animated: true, completion: nil)
                return
            }
        }
    }

    /// Bouton fixe du bas : participer, quitter ou annuler selon le rôle.
    @objc func button_join_leave_see() {
        AnalyticsLoggerManager.logEvent(name: Event_detail_action_participate)
        guard let currentUserId = UserDefaults.currentUser?.sid else { return }

        if event?.isMember ?? false {
            if event?.author?.uid == currentUserId {
                // Delete Event
                let customAlert = MJAlertController()
                let buttonAccept = MJAlertButtonType(title: "params_cancel_event_pop_bt_delete".localized, titleStyle: ApplicationTheme.getFontCourantBoldBlanc(), bgColor: .appOrange, cornerRadius: -1)
                let buttonCancel = MJAlertButtonType(title: "params_cancel_event_pop_bt_cancel".localized, titleStyle: ApplicationTheme.getFontCourantBoldBlanc(), bgColor: .appOrangeLight_50, cornerRadius: -1)

                customAlert.configureAlert(alertTitle: "params_cancel_event_pop_title".localized, message: "params_cancel_event_pop_message".localized, buttonrightType: buttonAccept, buttonLeftType: buttonCancel, titleStyle: ApplicationTheme.getFontCourantBoldOrange(), messageStyle: ApplicationTheme.getFontCourantRegularNoir(), mainviewBGColor: .white, mainviewRadius: 35)

                customAlert.alertTagName = .DeleteEvent
                customAlert.delegate = self
                customAlert.show()
            } else {
                // Quit Event : même feuille de confirmation que le bandeau « Vous êtes inscrit·e » (EN-9897)
                unregister()
            }
        } else {
            // Join Event
            joinLeaveEvent()
        }
    }

    /// « Écrire » / « Contacter l'organisateur » : ouvre la conversation privée avec l'organisateur
    /// (créée si elle n'existe pas : l'appel est idempotent côté serveur).
    private func writeToOrganizer() {
        guard let author = event?.author else { return }
        SVProgressHUD.show()
        MessagingService.createOrGetConversation(userId: "\(author.uid)") { [weak self] conversation, error in
            SVProgressHUD.dismiss()
            guard let self = self else { return }
            guard let convId = conversation?.uid else {
                SVProgressHUD.showError(withStatus: error?.message ?? "message_error_create_conversation".localized)
                return
            }
            let sb = UIStoryboard.init(name: StoryboardName.messages, bundle: nil)
            if let vc = sb.instantiateViewController(withIdentifier: "detailMessagesVC") as? ConversationDetailMessagesViewController {
                vc.setupFromOtherVC(conversationId: convId, title: author.displayName, isOneToOne: true, conversation: conversation)
                self.present(vc, animated: true)
            }
        }
    }

    /// Ouvre une fiche « Bon à savoir » (écran des fiches).
    private func openSheet(id: String) {
        EventSheetPresenter.present(sheetId: id, from: self)
    }

    // MARK: - Création Post / Survey

    func showCreatePost() {
        let sb = UIStoryboard(name: StoryboardName.neighborhoodMessage, bundle: nil)
        if let vc = sb.instantiateViewController(withIdentifier: "addPostVC") as? NeighborhoodPostAddViewController {
            vc.eventId = self.eventId
            vc.isNeighborhood = false
            self.navigationController?.present(vc, animated: true)
        }
    }

    func showCreateSurvey() {
        let sb = UIStoryboard(name: StoryboardName.survey, bundle: nil)
        if let vc = sb.instantiateViewController(withIdentifier: "create_survey") as? CreateSurveyViewController {
            vc.eventId = self.eventId
            vc.delegate = self
            vc.modalPresentationStyle = .fullScreen
            self.navigationController?.present(vc, animated: true)
        }
    }

    // MARK: - Agenda

    func addToCalendar() {
        let store = EKEventStore()
        store.requestAccess(to: .event) { granted, error in
            if granted && error == nil {
                self.showPopCalendar()
            }
            else {
                DispatchQueue.main.async {
                    let alertVC = MJAlertController()
                    alertVC.alertTagName = .AcceptSettings
                    let buttonCancel = MJAlertButtonType(title: "event_add_contact_refuse".localized,
                                                         titleStyle: ApplicationTheme.getFontCourantBoldBlanc(),
                                                         bgColor: .appOrangeLight,
                                                         cornerRadius: -1)
                    let buttonValidate = MJAlertButtonType(title: "event_add_contact_activate".localized,
                                                           titleStyle: ApplicationTheme.getFontCourantBoldBlanc(),
                                                           bgColor: .appOrange,
                                                           cornerRadius: -1)

                    alertVC.configureAlert(alertTitle: "errorSettings".localized,
                                           message: "event_add_contact_error".localized,
                                           buttonrightType: buttonValidate,
                                           buttonLeftType: buttonCancel,
                                           titleStyle: ApplicationTheme.getFontCourantBoldOrange(),
                                           messageStyle: ApplicationTheme.getFontCourantRegularNoir(),
                                           mainviewBGColor: .white,
                                           mainviewRadius: 35,
                                           isButtonCloseHidden: true)

                    alertVC.delegate = self
                    alertVC.show()
                }
            }
        }
    }

    func showPopCalendar() {
        DispatchQueue.main.async {
            let alertVC = MJAlertController()
            alertVC.alertTagName = .AcceptAdd
            let buttonCancel = MJAlertButtonType(title: "event_add_contact_no".localized,
                                                 titleStyle: ApplicationTheme.getFontCourantBoldBlanc(),
                                                 bgColor: .appOrangeLight,
                                                 cornerRadius: -1)
            let buttonValidate = MJAlertButtonType(title: "event_add_contact_yes".localized,
                                                   titleStyle: ApplicationTheme.getFontCourantBoldBlanc(),
                                                   bgColor: .appOrange,
                                                   cornerRadius: -1)
            alertVC.configureAlert(alertTitle: "event_add_contact_title".localized,
                                   message: "event_add_contact_description".localized,
                                   buttonrightType: buttonValidate,
                                   buttonLeftType: buttonCancel,
                                   titleStyle: ApplicationTheme.getFontCourantBoldOrange(),
                                   messageStyle: ApplicationTheme.getFontCourantRegularNoir(),
                                   mainviewBGColor: .white,
                                   mainviewRadius: 35,
                                   isButtonCloseHidden: true)

            alertVC.delegate = self
            alertVC.show()
        }
    }

    func showAddCalendar() {
        let store = EKEventStore()
        store.requestAccess(to: .event) { granted, _ in
            if granted {
                let ekEvent = EKEvent(eventStore: store)
                ekEvent.title = self.event?.title
                ekEvent.startDate = self.event?.getMetadateStartDate()
                ekEvent.endDate = self.event?.getMetadateEndDate()

                if let _url = self.event?.onlineEventUrl,
                   let url = URL(string: _url) {
                    ekEvent.url = url
                }
                else if let _lat = self.event?.location?.latitude,
                        let _long = self.event?.location?.longitude {
                    let structLoc = EKStructuredLocation()
                    structLoc.geoLocation = CLLocation(latitude: _lat, longitude: _long)
                    structLoc.title = self.event?.addressName
                    ekEvent.structuredLocation = structLoc
                    ekEvent.location = self.event?.addressName
                }

                DispatchQueue.main.async {
                    let vc = EKEventEditViewController()
                    vc.editViewDelegate = self
                    vc.event = ekEvent
                    vc.eventStore = store
                    self.present(vc, animated: true, completion: nil)
                }
            }
        }
    }
}

// MARK: - MJAlertControllerDelegate
extension EventDetailFeedViewController: MJAlertControllerDelegate {
    func validateLeftButton(alertTag: MJAlertTAG) {}

    func validateRightButton(alertTag: MJAlertTAG) {
        // Tag .None => confirmation pour quitter
        if alertTag == .None {
            self.event?.isMember = false
            // on conserve isAfterCreation, mais on n’en fait rien ici
            isAfterCreation = false
            applyEvent(keepToast: false)
            self.sendLeaveGroup()
        }

        // Tag .DeleteEvent => confirmation pour annuler/supprimer
        if alertTag == .DeleteEvent {
            SVProgressHUD.show()
            EventService.cancelEvent(eventId: eventId) { event, error in
                SVProgressHUD.dismiss()
                if error == nil {
                    NotificationCenter.default.post(name: NSNotification.Name(rawValue: kNotificationEventUpdate), object: nil)
                    self.navigationController?.dismiss(animated: true)
                }
            }
        }

        // Paramètres pour autoriser l’accès au calendrier
        if alertTag == .AcceptSettings {
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url, options: [:])
            }
        }

        // Ajout au calendrier
        if alertTag == .AcceptAdd {
            self.showAddCalendar()
        }
    }

    func closePressed(alertTag: MJAlertTAG) {}
}

// MARK: - Navigation et actions de la page
extension EventDetailFeedViewController {
    func goBack() {
        self.navigationController?.dismiss(animated: true)
    }

    func showAgenda() {
        self.addToCalendar()
    }

    func share() {
        var baseUrl = "https://www.entourage.social/app/"
        if NetworkManager.sharedInstance.getBaseUrl().contains("preprod") {
            baseUrl = "https://preprod.entourage.social/app/"
        }
        guard let _event = event else { return }
        let fullUrl = baseUrl + "outings/" + _event.uuid_v2
        let title = "share_event".localized + "\n" + _event.title + ": "

        let shareText = "\(title)\n\n\(fullUrl)"
        let activityViewController = UIActivityViewController(activityItems: [shareText], applicationActivities: nil)
        present(activityViewController, animated: true, completion: nil)

        AnalyticsLoggerManager.logEvent(name: event_share)
    }

    func showWebUrl(url: URL) {
        WebLinkManager.openUrl(url: url, openInApp: true, presenterViewController: self)
    }

    func showMembers() {
        // Ouvre la liste des participants
        if let navVC = UIStoryboard(name: StoryboardName.neighborhood, bundle: nil)
            .instantiateViewController(withIdentifier: "users_groupNav") as? UINavigationController,
           let vc = navVC.topViewController as? NeighBorhoodEventListUsersViewController {
            vc.event = event
            vc.isEvent = true
            present(navVC, animated: true)
        }
    }

    func unregister() {
        // Feuille de confirmation en bas d'écran (EN-9897) ; « Rester inscrit·e » ferme simplement.
        EventUnregisterSheet.present(from: self) { [weak self] in
            self?.unregisterFromBanner()
        }
    }

    func showDiscussion() {
        SVProgressHUD.show()
        MessagingService.getDetailConversation(conversationId: self.event?.uuid_v2 ?? "") { conversation, error in
            SVProgressHUD.dismiss()
            if let convId = conversation?.uid {
                let sb = UIStoryboard.init(name: StoryboardName.messages, bundle: nil)
                if let vc = sb.instantiateViewController(withIdentifier: "detailMessagesVC") as? ConversationDetailMessagesViewController {
                    vc.setupFromOtherVC(conversationId: convId, title: self.event?.title, isOneToOne: false, conversation: conversation, outingId: self.eventId)
                    vc.type = "outing"

                    if let presentedVC = self.presentedViewController {
                        if presentedVC is ConversationDetailMessagesViewController { return }
                        presentedVC.dismiss(animated: true) {
                            self.present(vc, animated: true, completion: nil)
                        }
                    } else {
                        self.present(vc, animated: true, completion: nil)
                    }
                }
            } else {
                SVProgressHUD.showError(withStatus: "Une erreur est survenue")
            }
        }
    }

    func showPlace() {
        // Si l’événement est annulé => on ne fait rien
        if event?.isCanceled() ?? false {
            return
        }

        // Événement en ligne => ouvre l’URL
        if event?.isOnline ?? false,
           let urlStr = event?.onlineEventUrl,
           let url = URL(string: urlStr) {
            WebLinkManager.openUrl(url: url, openInApp: false, presenterViewController: self)
        }
        else {
            // Événement physique => ouvre Plans/Maps
            if let _address = event?.metadata?.display_address?.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
                let mapString = String(format: "https://maps.apple.com/?address=%@", _address)
                if let url = URL(string: mapString) {
                    WebLinkManager.openUrl(url: url, openInApp: false, presenterViewController: self)
                }
            }
        }
    }
}

// MARK: - EKEventEditViewDelegate
extension EventDetailFeedViewController: EKEventEditViewDelegate {
    func eventEditViewController(_ controller: EKEventEditViewController,
                                 didCompleteWith action: EKEventEditViewAction) {
        controller.dismiss(animated: true, completion: nil)
    }
}

// MARK: - CreateSurveyValidationDelegate
extension EventDetailFeedViewController: CreateSurveyValidationDelegate {
    func onSurveyCreate() {
        // Lorsqu’on revient de l’écran de création de sondage, on re-charge l’event
        self.getEventDetail()
    }
}

// MARK: - AmbassadorAskNotificationPopupDelegate
extension EventDetailFeedViewController: AmbassadorAskNotificationPopupDelegate {
    func joinAsOrganizer() {
        SVProgressHUD.show()
        EventService.joinEventAsOrganizer(eventId: eventId) { _, _ in
            SVProgressHUD.dismiss()
        }
    }

    func justParticipate() {
        SVProgressHUD.show()
        EventService.joinEvent(eventId: eventId) { _, _ in
            SVProgressHUD.dismiss()
        }
    }
}

// MARK: - EventParamDelegate
extension EventDetailFeedViewController: EventParamDelegate {
    func reloadView() {
        updateEvent()
    }
}
