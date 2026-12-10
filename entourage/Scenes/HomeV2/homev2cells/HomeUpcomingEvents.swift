//
//  HomeUpcomingEvents.swift
//  entourage
//
//  Section « Événements à venir » de la home (EN-9939) : fusion des événements où le membre est inscrit et de ceux
//  qui lui sont proches (l'appel de l'onglet Événements), et format court de la date des cartes.
//

import Foundation

/// Un événement de la section « Événements à venir », avec son badge « ✓ Inscrit » ou non.
struct HomeUpcomingEventItem {
    let event: Event
    let isRegistered: Bool
}

enum HomeUpcomingEvents {

    /// Nombre maximal d'événements affichés sur la home.
    static let maxCount = 5

    /// Seuls les événements à venir ou en cours comptent : ni annulé ni terminé. Sans date, on le garde (comme l'onglet).
    static func isUpcoming(_ event: Event, now: Date) -> Bool {
        guard !event.isCanceled() else { return false }
        let dates = event.getStartEndDate()
        guard let end = dates.endDate ?? dates.startDate else { return true }
        return end >= now
    }

    /// Inscrits d'abord, puis les autres événements proches, chaque groupe par date croissante ; un événement présent dans
    /// les deux listes n'apparaît qu'une fois (comme inscrit) ; 5 au plus.
    static func merge(registered: [Event], nearby: [Event], now: Date = Date(), limit: Int = maxCount) -> [HomeUpcomingEventItem] {
        var seen = Set<Int>()
        var mine = [Event]()
        var others = [Event]()
        // `users/me/outings` : ce sont des inscriptions. Un événement proche marqué `member` en est aussi une.
        for event in registered where isUpcoming(event, now: now) && seen.insert(event.uid).inserted { mine.append(event) }
        for event in nearby where isUpcoming(event, now: now) && !seen.contains(event.uid) {
            seen.insert(event.uid)
            if event.isMember == true { mine.append(event) } else { others.append(event) }
        }
        let ordered = sortedByStartDate(mine).map { HomeUpcomingEventItem(event: $0, isRegistered: true) }
            + sortedByStartDate(others).map { HomeUpcomingEventItem(event: $0, isRegistered: false) }
        return Array(ordered.prefix(limit))
    }

    /// Ce que la section doit montrer d'après les deux appels (`nil` : un appel n'a pas répondu, ou a échoué).
    /// - des événements : la liste ; un appel en échec n'empêche pas d'afficher ceux de l'autre ;
    /// - aucun événement alors que les deux appels ont répondu : liste vide, c'est l'état vide ;
    /// - aucun événement et un appel manquant : `nil`, rien n'est affiché (on ne sait pas s'il n'y en a vraiment aucun).
    static func items(registered: [Event]?, nearby: [Event]?, now: Date = Date()) -> [HomeUpcomingEventItem]? {
        guard registered != nil || nearby != nil else { return nil }
        let merged = merge(registered: registered ?? [], nearby: nearby ?? [], now: now)
        if !merged.isEmpty { return merged }
        return registered != nil && nearby != nil ? [] : nil
    }

    private static func sortedByStartDate(_ events: [Event]) -> [Event] {
        events.enumerated().sorted { lhs, rhs in
            let left = lhs.element.getStartEndDate().startDate ?? .distantFuture
            let right = rhs.element.getStartEndDate().startDate ?? .distantFuture
            return left == right ? lhs.offset < rhs.offset : left < right
        }.map { $0.element }
    }

    // MARK: - Date courte

    /// « Jeu. 11 déc. à 18 h » (« à 18 h 30 » avec des minutes) ; en anglais « Thu, Dec 11 at 6:30 PM ».
    static func shortDate(_ date: Date, locale: Locale = Locale.getPreferredLocale(), timeZone: TimeZone = .current) -> String {
        let day = DateFormatter()
        day.locale = locale
        day.timeZone = timeZone
        day.setLocalizedDateFormatFromTemplate("EEEdMMM")
        let dayText = day.string(from: date)
        let capitalizedDay = dayText.prefix(1).uppercased() + dayText.dropFirst()

        let time = DateFormatter()
        time.locale = locale
        time.timeZone = timeZone
        if locale.languageCode == "fr" {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = timeZone
            let parts = calendar.dateComponents([.hour, .minute], from: date)
            let minute = parts.minute ?? 0
            let hourText = "\(parts.hour ?? 0) h" + (minute == 0 ? "" : String(format: " %02d", minute))
            return "\(capitalizedDay) à \(hourText)"
        }
        time.setLocalizedDateFormatFromTemplate("jm")
        return "\(capitalizedDay) at \(time.string(from: date))"
    }
}
