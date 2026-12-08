import XCTest

/// Pagination des listes d'onglets sur le `StubBackend` (équivalent iOS de `ListPaginationScenarioTest` côté Android).
///
/// Avec `UITEST_LISTS=many`, chaque liste (groupes, événements, entraide) renvoie une page 1 pleine, puis une page 2
/// courte, puis rien. L'écran n'a donc la suite que si l'app la redemande en défilant : on ouvre l'onglet, on défile, et on
/// vérifie dans le journal des requêtes que la page 2 est partie. Une pagination cassée (page jamais redemandée) fait
/// échouer le test avec la liste des requêtes réellement envoyées.
final class ListPaginationUITests: UITestCase {

    /// Ordre de la barre d'onglets (cf. `MainTabbarViewController`).
    private enum Tab: Int {
        case home, actions, events, messages, groups
    }

    private let maxSwipes = 12

    private func open(_ tab: Tab, file: StaticString = #filePath, line: UInt = #line) {
        let button = app.tabBars.buttons.element(boundBy: tab.rawValue)
        XCTAssertTrue(button.waitForExistence(timeout: 20), "Onglet \(tab) introuvable", file: file, line: line)
        button.tap()
        XCTAssertTrue(button.isSelected, "L'onglet \(tab) devrait être sélectionné", file: file, line: line)
    }

    /// Numéros de page demandés (`page=N`) pour les requêtes de ces signatures.
    private func pagesRequested(_ signatures: [String]) -> Set<Int> {
        var pages = Set<Int>()
        for request in sentRequests where signatures.contains(request.signature) {
            let page = request.query.split(separator: "&")
                .first { $0.hasPrefix("page=") }
                .flatMap { Int($0.dropFirst("page=".count)) } ?? 1
            pages.insert(page)
        }
        return pages
    }

    /// Ouvre l'onglet, vérifie que la page 1 est demandée, puis défile jusqu'à ce que la page 2 soit demandée.
    private func assertNextPageIsRequested(
        tab: Tab, name: String, signatures: [String], file: StaticString = #filePath, line: UInt = #line
    ) {
        launchApp(environment: ["UITEST_LISTS": "many"])
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20), file: file, line: line)

        open(tab, file: file, line: line)
        let firstPageDeadline = Date().addingTimeInterval(15)
        while !pagesRequested(signatures).contains(1) && Date() < firstPageDeadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        }
        XCTAssertTrue(pagesRequested(signatures).contains(1),
                      "\(name) : la page 1 n'a jamais été demandée. Envoyées : \(sentRequests.map(\.signature))",
                      file: file, line: line)
        screenshot("\(name) - page 1")

        var swipes = 0
        while !pagesRequested(signatures).contains(2) && swipes < maxSwipes {
            app.swipeUp()
            // Laisse partir la requête de la page suivante.
            RunLoop.current.run(until: Date().addingTimeInterval(1))
            swipes += 1
        }
        screenshot("\(name) - après défilement")

        XCTAssertTrue(pagesRequested(signatures).contains(2),
                      "\(name) : la page 2 n'a pas été demandée après \(swipes) défilements. Envoyées : \(sentRequests.map { "\($0.signature) \($0.query)" })",
                      file: file, line: line)
    }

    func testGroupsTabRequestsNextPageWhenScrolling() {
        assertNextPageIsRequested(tab: .groups, name: "Groupes", signatures: ["GET neighborhoods"])
    }

    func testEventsTabRequestsNextPageWhenScrolling() {
        assertNextPageIsRequested(tab: .events, name: "Événements", signatures: ["GET outings"])
    }

    func testActionsTabRequestsNextPageWhenScrolling() {
        // L'onglet Entraide ouvre les demandes ou les contributions selon le profil : l'une ou l'autre suffit.
        assertNextPageIsRequested(tab: .actions, name: "Entraide", signatures: ["GET solicitations", "GET contributions"])
    }
}
