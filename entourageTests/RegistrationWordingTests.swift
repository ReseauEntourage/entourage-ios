import XCTest
@testable import entourage

/// EN-9897 : « inscrit·e » s'accorde au genre de l'utilisateur connecté.
final class RegistrationWordingTests: XCTestCase {

    func testKeyFollowsGender() {
        XCTAssertEqual(RegistrationWording.key("event_x", gender: "female"), "event_x_female")
        XCTAssertEqual(RegistrationWording.key("event_x", gender: "male"), "event_x_male")
        XCTAssertEqual(RegistrationWording.key("event_x", gender: "secret"), "event_x")
        XCTAssertEqual(RegistrationWording.key("event_x", gender: ""), "event_x")
        XCTAssertEqual(RegistrationWording.key("event_x", gender: nil), "event_x")
    }

    func testBannerTitleByGender() {
        let key = "event_detail_registered_banner_title"
        XCTAssertEqual(RegistrationWording.text(key, gender: "female"), "Vous êtes inscrite")
        XCTAssertEqual(RegistrationWording.text(key, gender: "male"), "Vous êtes inscrit")
        XCTAssertEqual(RegistrationWording.text(key, gender: "secret"), "Vous êtes inscrit·e")
        XCTAssertEqual(RegistrationWording.text(key, gender: nil), "Vous êtes inscrit·e")
    }

    func testStayButtonByGender() {
        let key = "event_unregister_modal_stay"
        XCTAssertEqual(RegistrationWording.text(key, gender: "female"), "Rester inscrite")
        XCTAssertEqual(RegistrationWording.text(key, gender: "male"), "Rester inscrit")
        XCTAssertEqual(RegistrationWording.text(key, gender: "secret"), "Rester inscrit·e")
    }

    /// improve-event-journey : titre de l'écran de confirmation après « Participer ».
    func testJoinedTitleByGender() {
        let key = "event_joined_title"
        XCTAssertEqual(RegistrationWording.text(key, gender: "female"), "Vous êtes inscrite !")
        XCTAssertEqual(RegistrationWording.text(key, gender: "male"), "Vous êtes inscrit !")
        XCTAssertEqual(RegistrationWording.text(key, gender: "secret"), "Vous êtes inscrit(e) !")
        XCTAssertEqual(RegistrationWording.text(key, gender: nil), "Vous êtes inscrit(e) !")
        XCTAssertEqual(RegistrationWording.text(key, gender: "valeur-inattendue"), "Vous êtes inscrit(e) !")
    }

    func testFallsBackToBaseWhenVariantIsMissing() {
        // Clé sans variante genrée : on retombe sur le libellé de base (ici la clé elle-même, non traduite).
        XCTAssertEqual(RegistrationWording.text("event_unregister_modal_title", gender: "female"),
                       "event_unregister_modal_title".localized)
    }

    /// improve-event-journey : message pré-rempli de l'écran de confirmation (Q12), sans jour ni quartier.
    func testWelcomeMessageTemplateUsesTheFirstName() {
        XCTAssertEqual(EventJoinedModel.messageTemplate(firstName: "Paul"),
                       "Bonjour à tous ! Je m'appelle Paul et j'ai hâte de vous rencontrer !")
        XCTAssertEqual(EventJoinedModel.messageTemplate(firstName: "  Paul "),
                       "Bonjour à tous ! Je m'appelle Paul et j'ai hâte de vous rencontrer !")
    }

    func testWelcomeMessageTemplateWithoutFirstName() {
        let expected = "Bonjour à tous ! J'ai hâte de vous rencontrer !"
        XCTAssertEqual(EventJoinedModel.messageTemplate(firstName: nil), expected)
        XCTAssertEqual(EventJoinedModel.messageTemplate(firstName: ""), expected)
        XCTAssertEqual(EventJoinedModel.messageTemplate(firstName: "-"), expected)
    }
}
