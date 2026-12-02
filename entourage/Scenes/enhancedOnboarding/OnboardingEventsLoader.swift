//
//  OnboardingEventsLoader.swift
//  entourage
//
//  Chargement des événements de l'écran de fin d'onboarding (EN-9894) :
//  1. première page filtrée par les centres d'intérêt choisis ;
//  2. si elle est vide, première page sans filtre d'intérêts (toute la zone) ;
//  3. si elle est encore vide, aucun événement (écran « no_event »).
//  Les pages suivantes sont chargées en arrière-plan jusqu'à une page incomplète.
//

import Foundation

final class OnboardingEventsLoader {

    /// Charge une page (à partir de 1) pour ces intérêts (vide = pas de filtre) ; `nil` en cas d'erreur.
    typealias Fetch = (_ page: Int, _ interests: [String], _ completion: @escaping ([Event]?) -> Void) -> Void

    static let pageSize = 10

    private let pageSize: Int
    private let fetch: Fetch

    init(pageSize: Int = OnboardingEventsLoader.pageSize, fetch: @escaping Fetch) {
        self.pageSize = pageSize
        self.fetch = fetch
    }

    /// - Parameters:
    ///   - onFirstPage: appelé une fois ; `events` vide = aucun événement. `filteredByInterests` est faux quand
    ///     le repli sans filtre a été utilisé.
    ///   - onNextPage: appelé pour chaque page suivante non vide.
    func load(interests: [String],
              onFirstPage: @escaping (_ events: [Event], _ filteredByInterests: Bool) -> Void,
              onNextPage: @escaping (_ events: [Event]) -> Void) {
        fetch(1, interests) { [self] filtered in
            if let filtered = filtered, !filtered.isEmpty {
                onFirstPage(filtered, !interests.isEmpty)
                loadNextPages(after: filtered.count, interests: interests, page: 2, onNextPage: onNextPage)
                return
            }
            guard !interests.isEmpty else {
                onFirstPage([], false)
                return
            }
            fetch(1, []) { [self] all in
                guard let all = all, !all.isEmpty else {
                    onFirstPage([], false)
                    return
                }
                onFirstPage(all, false)
                loadNextPages(after: all.count, interests: [], page: 2, onNextPage: onNextPage)
            }
        }
    }

    private func loadNextPages(after lastPageCount: Int, interests: [String], page: Int,
                               onNextPage: @escaping ([Event]) -> Void) {
        guard lastPageCount >= pageSize else { return }
        fetch(page, interests) { [self] events in
            guard let events = events, !events.isEmpty else { return }
            onNextPage(events)
            loadNextPages(after: events.count, interests: interests, page: page + 1, onNextPage: onNextPage)
        }
    }
}
