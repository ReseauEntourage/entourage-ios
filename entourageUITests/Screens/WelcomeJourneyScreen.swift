import XCTest

/// Page object du parcours de bienvenue sur l'accueil.
/// Les identifiants viennent de `HomeWelcomeJourneyView` (`welcome_step_<id>`, `_cta`, `_skip`, `_redo`).
struct WelcomeJourneyScreen {

    enum Step: String, CaseIterable {
        case video, national, webinar, papotages
    }

    /// État exposé par chaque carte (accessibilityValue) : todo / done / skipped.
    enum State: String {
        case todo, done, skipped
    }

    let app: XCUIApplication

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any)[identifier].firstMatch
    }

    // MARK: - Éléments

    func card(_ step: Step) -> XCUIElement { element("welcome_step_\(step.rawValue)") }
    func ctaButton(_ step: Step) -> XCUIElement { app.buttons["welcome_step_\(step.rawValue)_cta"] }
    func skipButton(_ step: Step) -> XCUIElement { app.buttons["welcome_step_\(step.rawValue)_skip"] }
    /// « Étape N » au-dessus du titre de la carte (affiché quel que soit l'état de l'étape).
    func stepNumber(_ step: Step) -> XCUIElement { app.staticTexts["welcome_step_\(step.rawValue)_number"] }
    func redoButton(_ step: Step) -> XCUIElement { app.buttons["welcome_step_\(step.rawValue)_redo"] }

    /// Barres de progression (une par étape) : le label est lu par VoiceOver, ex. « 1 étape faite sur 4 ».
    var progress: XCUIElement { element("welcome_journey_progress") }
    var moreButton: XCUIElement { app.buttons["welcome_journey_more"] }

    // MARK: - Lecture

    func state(of step: Step) -> State? {
        (card(step).value as? String).flatMap(State.init(rawValue:))
    }

    // MARK: - Actions

    /// Attend l'affichage du parcours (le summary fake data doit être chargé).
    @discardableResult
    func waitUntilVisible(timeout: TimeInterval = 20) -> Bool {
        card(.video).waitForExistence(timeout: timeout)
    }

    /// Carrousel horizontal des cartes d'étape.
    var carousel: XCUIElement { element("welcome_journey_carousel") }

    /// Dans la fenêtre, de côté comme en hauteur (sans interroger `isHittable`, qui échoue hors écran).
    private func isInsideWindow(_ element: XCUIElement) -> Bool {
        guard element.exists else { return false }
        let frame = element.frame
        let window = app.windows.firstMatch.frame
        return frame.minX >= 0 && frame.maxX <= window.width && frame.minY >= 0 && frame.maxY <= window.height
    }

    /// Fait défiler l'accueil (vers le haut) et le carrousel (de côté) jusqu'à ce que l'élément soit touchable.
    func scrollTo(_ target: XCUIElement, maxSwipes: Int = 14) {
        var swipes = 0
        let window = app.windows.firstMatch.frame
        while !(isInsideWindow(target) && target.isHittable) && swipes < maxSwipes {
            // Carrousel au moins en partie visible (avec une police agrandie il peut être plus haut que l'écran).
            let carouselVisible = carousel.exists && carousel.frame.maxY > 60 && carousel.frame.minY < window.height - 60
            if target.exists, carouselVisible, target.frame.maxX > window.width {
                swipeCarousel(left: true, window: window)
            } else if target.exists, carouselVisible, target.frame.minX < 0 {
                swipeCarousel(left: false, window: window)
            } else {
                app.swipeUp()
            }
            swipes += 1
        }
    }

    /// Défile le carrousel horizontalement, au milieu de sa partie visible à l'écran.
    private func swipeCarousel(left: Bool, window: CGRect) {
        let top = max(carousel.frame.minY, 0), bottom = min(carousel.frame.maxY, window.height)
        let y = (top + bottom) / 2
        let from = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: window.width * (left ? 0.85 : 0.15), dy: y))
        let to = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: window.width * (left ? 0.15 : 0.85), dy: y))
        from.press(forDuration: 0.05, thenDragTo: to)
    }

    /// Attend qu'une carte atteigne l'état attendu.
    @discardableResult
    func waitForState(_ expected: State, of step: Step, timeout: TimeInterval = 10) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if state(of: step) == expected { return true }
            RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        } while Date() < deadline
        return state(of: step) == expected
    }

    func skip(_ step: Step) {
        let button = skipButton(step)
        scrollTo(button)
        button.tap()
    }

    func tapCTA(_ step: Step) {
        let button = ctaButton(step)
        scrollTo(button)
        button.tap()
    }

    // MARK: - Tableau debug (long click sur le logo)

    var logo: XCUIElement { element("home_logo") }

    func toggleDebugPanel() {
        logo.press(forDuration: 1.2)
    }

    func debugRow(_ step: Step) -> XCUIElement { element("welcome_debug_row_\(step.rawValue)") }
}
