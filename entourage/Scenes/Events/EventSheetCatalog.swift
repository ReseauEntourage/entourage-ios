//
//  EventSheetCatalog.swift
//  entourage
//
//  Catalogue des fiches « Bon à savoir » du participant (change improve-event-journey).
//  Ici, les métadonnées affichées dans la liste de la page d'un événement (titre, durée de lecture,
//  pastille de couleur, icône) et l'identifiant utilisé par le lien profond `/app/event-sheets/<id>`.
//  Le contenu des fiches est dans EventSheetContent.swift.
//

import Foundation

struct EventSheet: Equatable, Identifiable {
    /// Identifiant stable, repris dans le lien profond `…/app/event-sheets/<id>`.
    let id: String
    /// Clé de traduction du titre.
    let titleKey: String
    let readMinutes: Int
    /// Couleurs de la pastille de la maquette (fond, glyphe), en hexadécimal.
    let tileBackgroundHex: String
    let tileForegroundHex: String
    /// Symbole SF Symbols (iOS 14) de la pastille.
    let symbolName: String

    var title: String { titleKey.localized }
}

enum EventSheetCatalog {

    /// Fiches du participant, dans l'ordre d'affichage de la maquette.
    static let participantSheets: [EventSheet] = [
        EventSheet(id: "welcome", titleKey: "event_sheet_welcome_title", readMinutes: 2,
                   tileBackgroundHex: "#E2F4F4", tileForegroundHex: "#2F8F92", symbolName: "face.smiling"),
        EventSheet(id: "how-it-works", titleKey: "event_sheet_how_title", readMinutes: 1,
                   tileBackgroundHex: "#FEEAE3", tileForegroundHex: "#F55F24", symbolName: "calendar"),
        EventSheet(id: "safe-space", titleKey: "event_sheet_safe_title", readMinutes: 2,
                   tileBackgroundHex: "#FDE7EF", tileForegroundHex: "#D0507E", symbolName: "shield"),
        EventSheet(id: "going-alone", titleKey: "event_sheet_alone_title", readMinutes: 2,
                   tileBackgroundHex: "#FFF3D1", tileForegroundHex: "#C98A00", symbolName: "person.2")
        // « Questions fréquentes » (identifiant `faq`, pastille `#ECE9FB` / `#6A5ACD`) : listée quand ses textes
        // seront livrés (une seule réponse sur sept est écrite dans la maquette).
    ]

    static func sheet(withId id: String) -> EventSheet? {
        participantSheets.first { $0.id == id }
    }
}
