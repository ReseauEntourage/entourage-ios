//
//  EventDetailViewModel.swift
//  entourage
//
//  État de la page d'un événement rendue en SwiftUI (change improve-event-journey).
//  Le modèle de vue ne fait pas d'appel réseau : le contrôleur hôte (EventDetailFeedViewController)
//  charge l'événement avec les services existants à callbacks et pousse le résultat ici ;
//  les actions de la page remontent à l'hôte par `EventDetailActions`.
//

import Foundation
import SwiftUI

/// Actions que la page demande à son hôte UIKit (navigation, alertes, services).
struct EventDetailActions {
    var back: () -> Void = {}
    var share: () -> Void = {}
    var settings: () -> Void = {}
    var showMembers: () -> Void = {}
    var showPlace: () -> Void = {}
    var showDiscussion: () -> Void = {}
    /// Bouton fixe du bas : participer, quitter ou annuler selon le rôle.
    var primaryAction: () -> Void = {}
    var unregister: () -> Void = {}
    var dismissToast: () -> Void = {}
    var writeToOrganizer: () -> Void = {}
    var openSheet: (String) -> Void = { _ in }
    var openURL: (URL) -> Void = { _ in }
    var refresh: () -> Void = {}
}

/// Libellé et état du bouton fixe du bas.
struct EventDetailPrimaryButton: Equatable {
    let title: String
    let isEnabled: Bool
}

final class EventDetailViewModel: ObservableObject {

    @Published var event: Event?
    @Published var isLoading = true
    /// Le chargement de l'événement a échoué : l'écran d'erreur « Erreur serveur » / « Réessayer » s'affiche.
    @Published var loadFailed = false
    @Published var registrationStatus: EventRegistrationStatus = .hidden

    var actions = EventDetailActions()
    /// Vrai pour un utilisateur « Animateur » : la ligne d'association affiche « Événement Entourage ».
    var isEntourageEvent = false

    private let currentUserId: () -> Int?
    private let now: () -> Date

    init(currentUserId: @escaping () -> Int? = { UserDefaults.currentUser?.sid },
         now: @escaping () -> Date = { Date() }) {
        self.currentUserId = currentUserId
        self.now = now
    }

    // MARK: Rôle et blocs visibles

    var isCanceled: Bool { event?.isCanceled() ?? false }

    var isOrganizer: Bool {
        guard let authorId = event?.author?.uid, let userId = currentUserId() else { return false }
        return authorId == userId
    }

    var role: EventViewerRole {
        EventViewerRole(isMember: event?.isMember ?? false, isOrganizer: isOrganizer)
    }

    var blocks: EventDetailBlocks {
        let end = event.flatMap { Utils.getDateFromWSDateString($0.metadata?.ends_at) }
        return EventDetailVisibility.blocks(role: role, eventEnd: end, now: now())
    }

    /// La carte « Discussion de groupe » est réservée aux inscrits (organisateur compris).
    var showsDiscussionCard: Bool { event?.isMember ?? false }

    /// Le bandeau « Vous êtes inscrit·e » est pour les inscrits qui ne sont pas l'organisateur ;
    /// le toast « inscription annulée » prend sa place tant que l'utilisateur n'est pas ré-inscrit.
    func refreshRegistrationStatus(keepToast: Bool) {
        let isMember = event?.isMember ?? false
        if isMember && !isOrganizer {
            registrationStatus = .registered
        } else if keepToast && !isMember && registrationStatus == .cancelled {
            registrationStatus = .cancelled
        } else {
            registrationStatus = .hidden
        }
    }

    // MARK: Contenu affiché

    var title: String { event?.title ?? "" }

    var coverURL: URL? {
        guard let value = event?.metadata?.landscape_url else { return nil }
        return URL(string: value)
    }

    var membersText: String {
        let count = event?.membersCount ?? 0
        let key = count > 1 ? "event_members_cell_list" : "event_member_cell_list"
        return String(format: key.localized, count)
    }

    /// Pastilles des participants (3 au plus) : la photo, ou les initiales du participant quand il n'en a pas.
    struct MemberAvatar { let url: String?; let initials: String }

    var memberAvatars: [MemberAvatar] {
        (event?.members ?? []).prefix(3).map {
            MemberAvatar(url: ($0.imageUrl?.isEmpty == false) ? $0.imageUrl : nil, initials: Self.initials(of: $0.username ?? ""))
        }
    }

    /// Des participants ne sont pas représentés par une pastille : on l'indique par « ··· ».
    var hasMoreMembersThanAvatars: Bool { !memberAvatars.isEmpty && (event?.membersCount ?? 0) > memberAvatars.count }

    var dateText: String { event?.startDateNameFormatted ?? "" }

    /// « 15h00 - 17h00 » ; l'heure de fin n'est ajoutée que si elle est connue.
    var timeText: String {
        guard let event = event else { return "" }
        let start = event.startTimeFormatted
        guard event.metadata?.ends_at != nil else { return start }
        let end = event.endTimeFormatted
        return end.isEmpty ? start : "\(start) - \(end)"
    }

    var isOnline: Bool { event?.isOnline ?? false }

    var addressText: String {
        guard let event = event else { return "" }
        return isOnline ? (event.onlineEventUrl ?? "-") : (event.addressName ?? "-")
    }

    var placesText: String? {
        guard let limit = event?.metadata?.place_limit, limit > 0 else { return nil }
        return String(format: "event_places_detail".localized, limit)
    }

    var isReservedForWomen: Bool { event?.metadata?.reservedFemale ?? false }

    var organizerLine: String? {
        guard let author = event?.author else { return nil }
        return "event_top_cell_organised_by".localized + author.displayName
    }

    var organizerAvatarURL: String? { event?.author?.avatarURL }

    /// Initiales de l'organisateur (« Marie D. » → « MD »), pour la pastille quand il n'a pas de photo.
    var organizerInitials: String { Self.initials(of: event?.author?.displayName ?? "") }

    static func initials(of name: String) -> String {
        let letters = name.split(whereSeparator: { $0 == " " || $0 == "-" })
            .compactMap { $0.first { $0.isLetter } }
        return String(letters.prefix(2)).uppercased()
    }

    /// Le participant ne peut plus se désinscrire une fois l'événement passé : ni bandeau, ni bouton du bas.
    var showsPrimaryButton: Bool { role != .participant || blocks.allowsLeaving }
    var showsRegistrationBanner: Bool { registrationStatus != .registered || blocks.allowsLeaving }

    /// Nom de l'organisateur au format renvoyé par l'API (« Prénom N. »), pour « … sera là pour vous accueillir ».
    var hostName: String? {
        guard let name = event?.author?.displayName.trimmingCharacters(in: .whitespaces), !name.isEmpty else { return nil }
        return name
    }

    var associationLine: String? {
        if isEntourageEvent { return String(format: "event_top_cell_asso".localized, "Entourage") }
        if let partner = event?.author?.partner { return String(format: "event_top_cell_asso".localized, partner.name) }
        return nil
    }

    var descriptionText: String? {
        guard let text = event?.descriptionEvent, !text.isEmpty else { return nil }
        return text
    }

    /// Étiquettes d'accessibilité puis centres d'intérêt, comme l'ancienne cellule.
    var tags: [String] {
        guard let event = event else { return [] }
        var result = event.accessibilityTagTitles
        for interest in event.interests ?? [] {
            result.append(Metadatas.sharedInstance.tagsInterest?.getTagNameFrom(key: interest) ?? interest)
        }
        return result
    }

    var coordinate: (latitude: Double, longitude: Double)? {
        guard let event = event, !(event.isOnline ?? true),
              let lat = event.location?.latitude, let lon = event.location?.longitude,
              !(lat == 0 && lon == 0) else { return nil }
        return (lat, lon)
    }

    /// Complet : places limitées et participants connus, places atteintes. Ne concerne que les non-inscrits.
    var isFull: Bool {
        guard role == .visitor,
              let limit = event?.metadata?.place_limit, limit > 0,
              let count = event?.membersCount else { return false }
        return count >= limit
    }

    var primaryButton: EventDetailPrimaryButton {
        if isCanceled { return EventDetailPrimaryButton(title: "event_canceled".localized, isEnabled: false) }
        if isFull { return EventDetailPrimaryButton(title: "event_full_button".localized, isEnabled: false) }
        switch role {
        case .organizer: return EventDetailPrimaryButton(title: "event_params_cancel".localized, isEnabled: true)
        case .participant: return EventDetailPrimaryButton(title: "event_detail_quit_button".localized, isEnabled: true)
        case .visitor: return EventDetailPrimaryButton(title: "go_to_event_conversation".localized, isEnabled: true)
        }
    }

    /// Fiches affichées dans « Bon à savoir ».
    var sheets: [EventSheet] { EventSheetCatalog.participantSheets }
}
