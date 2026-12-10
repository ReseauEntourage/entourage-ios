//
//  EventDetailVisibility.swift
//  entourage
//
//  Quels blocs la page d'un événement affiche, selon le rôle de l'utilisateur et la date
//  (change improve-event-journey, parcours participant). Logique pure, sans UI, testée à part.
//

import Foundation

/// Rôle de l'utilisateur connecté vis-à-vis de l'événement affiché.
enum EventViewerRole: Equatable {
    /// Pas inscrit.
    case visitor
    /// Inscrit, sans être l'organisateur.
    case participant
    /// Créateur de l'événement.
    case organizer

    init(isMember: Bool, isOrganizer: Bool) {
        if isOrganizer {
            self = .organizer
        } else if isMember {
            self = .participant
        } else {
            self = .visitor
        }
    }
}

/// Blocs optionnels de la page d'un événement.
struct EventDetailBlocks: Equatable {
    /// Bandeau « Première fois ? » et bloc « La garantie conviviale ».
    var showsWelcomeGuarantee = false
    /// Lien « Une question, un besoin ? Contacter l'organisateur » : dans « La garantie conviviale » (visiteur) et
    /// dans « Avant l'événement » (inscrit).
    var showsContactOrganizer = false
    /// Pastille « Écrire » de la ligne « Organisé par ».
    var showsWriteToOrganizer = false
    /// Encart « Avant l'événement » (change add-participant-before-you-come).
    var showsBeforeTheEvent = false
    /// Bloc « Bon à savoir » (fiches du participant) : masqué une fois l'événement passé.
    var showsGoodToKnow = false
    /// « Se désinscrire » (bandeau) et « Quitter l'événement » (bouton du bas) : masqués une fois l'événement passé.
    var allowsLeaving = false
}

enum EventDetailVisibility {

    /// - Parameters:
    ///   - role: rôle de l'utilisateur.
    ///   - eventEnd: fin de l'événement (`metadata.ends_at`) ; à défaut, l'encart reste affiché.
    ///   - now: instant courant (injecté pour les tests).
    ///   - calendar: calendrier utilisé pour déterminer « la fin du jour de l'événement ».
    static func blocks(role: EventViewerRole,
                       eventEnd: Date?,
                       now: Date = Date(),
                       calendar: Calendar = .current) -> EventDetailBlocks {
        // Décision du PM : une fois l'événement passé, plus de « Bon à savoir », d'« Avant l'événement », de
        // « Se désinscrire », de « Quitter l'événement » ni de « Contacter l'organisateur » ; « Écrire » reste.
        let isBefore = isBeforeEndOfEventDay(eventEnd: eventEnd, now: now, calendar: calendar)
        switch role {
        case .visitor:
            return EventDetailBlocks(showsWelcomeGuarantee: true,
                                     showsContactOrganizer: isBefore,
                                     showsWriteToOrganizer: true,
                                     showsBeforeTheEvent: false,
                                     showsGoodToKnow: isBefore)
        case .participant:
            return EventDetailBlocks(showsWelcomeGuarantee: false,
                                     showsContactOrganizer: isBefore,
                                     showsWriteToOrganizer: true,
                                     showsBeforeTheEvent: isBefore,
                                     showsGoodToKnow: isBefore,
                                     allowsLeaving: isBefore)
        case .organizer:
            // Aucun des blocs du participant : la page de l'organisateur reste celle d'aujourd'hui.
            return EventDetailBlocks()
        }
    }

    /// Vrai jusqu'à la fin du jour de l'événement (23 h 59 de la date de fin).
    static func isBeforeEndOfEventDay(eventEnd: Date?, now: Date, calendar: Calendar) -> Bool {
        guard let eventEnd = eventEnd else { return true }
        guard let endOfDay = calendar.date(byAdding: DateComponents(day: 1), to: calendar.startOfDay(for: eventEnd)) else {
            return true
        }
        return now < endOfDay
    }
}
