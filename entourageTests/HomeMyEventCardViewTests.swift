import XCTest
@testable import entourage

/// Mise en page de la carte « Événements à venir » de l'accueil : le badge « Inscrit » doit garder sa taille naturelle.
/// Régression : avec une carte plus haute que ses textes (titre court, pas de lieu), le badge était étiré sur toute
/// la hauteur de la carte.
final class HomeMyEventCardViewTests: XCTestCase {

    private func makeEvent(title: String) throws -> Event {
        let json = #"{"id": 1, "uuid": "u1", "uuid_v2": "v1", "status": "open", "title": "\#(title)", "online": false, "members_count": 3, "metadata": {"starts_at": "2026-12-12T15:57:00.000+01:00"}}"#
        return try JSONDecoder().decode(Event.self, from: Data(json.utf8))
    }

    private func findView(withIdentifier id: String, in view: UIView) -> UIView? {
        if view.accessibilityIdentifier == id { return view }
        for subview in view.subviews {
            if let found = findView(withIdentifier: id, in: subview) { return found }
        }
        return nil
    }

    /// Place la carte dans une fenêtre, la laisse se mettre en page, et renvoie la carte et son badge.
    private func layout(_ event: Event) throws -> (card: UIView, badge: UIView) {
        let card = HomeMyEventCardView(item: HomeUpcomingEventItem(event: event, isRegistered: true))
        card.translatesAutoresizingMaskIntoConstraints = false
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 600))
        let host = UIViewController()
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.addSubview(card)
        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: host.view.topAnchor, constant: 100),
            card.leadingAnchor.constraint(equalTo: host.view.leadingAnchor, constant: 20)
        ])
        host.view.layoutIfNeeded()
        card.layoutIfNeeded()
        let badge = try XCTUnwrap(findView(withIdentifier: "home_my_event_badge", in: card), "Badge « Inscrit » introuvable")
        return (card, badge)
    }

    func testBadgeKeepsItsNaturalSizeWithAShortTitle() throws {
        // Contenu court : la carte (hauteur minimale 110 pt) est plus haute que ses textes.
        let (card, badge) = try layout(try makeEvent(title: "Café"))

        XCTAssertGreaterThanOrEqual(card.bounds.height, 110, "Hauteur minimale de la carte")
        XCTAssertLessThanOrEqual(badge.bounds.height, 40, "Le badge ne doit pas être étiré en hauteur (\(badge.bounds.height) pt)")
        XCTAssertLessThanOrEqual(badge.bounds.width, 120, "Le badge ne doit pas être étiré en largeur (\(badge.bounds.width) pt)")
        XCTAssertGreaterThan(badge.bounds.width, 40, "Le badge doit contenir « Inscrit »")
    }

    private func firstImageView(in view: UIView) -> UIImageView? {
        if let image = view as? UIImageView { return image }
        for subview in view.subviews {
            if let found = firstImageView(in: subview) { return found }
        }
        return nil
    }

    /// Une photo chargée a une hauteur naturelle (ici 600 pt) : elle ne doit pas décider de la hauteur de la carte.
    /// C'est ce qui rendait la carte très haute, avec un badge étiré dans l'espace en trop.
    func testATallPhotoDoesNotStretchTheCardNorTheBadge() throws {
        let card = HomeMyEventCardView(item: HomeUpcomingEventItem(event: try makeEvent(title: "Test event récurrent"), isRegistered: true))
        let image = try XCTUnwrap(firstImageView(in: card), "Photo introuvable")
        image.contentMode = .scaleAspectFill
        image.image = UIGraphicsImageRenderer(size: CGSize(width: 180, height: 600)).image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 180, height: 600))
        }

        card.translatesAutoresizingMaskIntoConstraints = false
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 900))
        let host = UIViewController()
        window.rootViewController = host
        window.makeKeyAndVisible()
        host.view.addSubview(card)
        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: host.view.topAnchor, constant: 100),
            card.leadingAnchor.constraint(equalTo: host.view.leadingAnchor, constant: 20)
        ])
        host.view.layoutIfNeeded()

        let badge = try XCTUnwrap(findView(withIdentifier: "home_my_event_badge", in: card))
        XCTAssertLessThanOrEqual(card.bounds.height, 160, "La photo ne doit pas dicter la hauteur de la carte (\(card.bounds.height) pt)")
        XCTAssertLessThanOrEqual(badge.bounds.height, 40, "Le badge ne doit pas être étiré en hauteur (\(badge.bounds.height) pt)")
    }

    func testBadgeKeepsItsNaturalSizeWithATwoLinesTitle() throws {
        let (_, badge) = try layout(try makeEvent(title: "Un événement dont le titre est assez long pour passer sur deux lignes"))

        XCTAssertLessThanOrEqual(badge.bounds.height, 40, "Le badge ne doit pas être étiré en hauteur (\(badge.bounds.height) pt)")
        XCTAssertLessThanOrEqual(badge.bounds.width, 120, "Le badge ne doit pas être étiré en largeur (\(badge.bounds.width) pt)")
    }

    /// Un événement sans inscription n'a pas de badge « Inscrit » : la ligne du badge est masquée.
    func testNoBadgeForAnEventTheMemberIsNotRegisteredTo() throws {
        let card = HomeMyEventCardView(item: HomeUpcomingEventItem(event: try makeEvent(title: "Café"), isRegistered: false))
        let badge = try XCTUnwrap(findView(withIdentifier: "home_my_event_badge", in: card))
        XCTAssertTrue(badge.superview?.isHidden == true, "La ligne du badge doit être masquée")
        XCTAssertFalse(card.accessibilityLabel?.contains("home_my_events_badge_a11y".localized) ?? false)
    }

    func testCardWidthAndAccessibilityForARegisteredEvent() throws {
        let (card, _) = try layout(try makeEvent(title: "Café"))
        XCTAssertEqual(card.bounds.width, 290, accuracy: 0.5)
        XCTAssertTrue(card.accessibilityLabel?.hasPrefix("home_my_events_badge_a11y".localized) ?? false, "VoiceOver annonce l'inscription")
    }
}
