import XCTest
@testable import entourage

/// Numéro et code saisis au clavier arabe : convertis en 0-9 avant l'envoi (sinon INVALID_PHONE_FORMAT).
final class PhoneDigitsTests: XCTestCase {

    func testArabicIndicDigitsBecomeAsciiDigits() {
        XCTAssertEqual("٠٦١٢٣٤٥٦٧٨".asciiDigits, "0612345678")
    }

    func testPersianDigitsBecomeAsciiDigits() {
        XCTAssertEqual("۰۶۱۲۳۴۵۶۷۸".asciiDigits, "0612345678")
    }

    func testAsciiNumberAndSeparatorsAreUnchanged() {
        XCTAssertEqual("+33 6 12-34-56-78".asciiDigits, "+33 6 12-34-56-78")
    }

    func testArabicPhoneIsFormattedLikeALatinOne() {
        XCTAssertEqual(Utils.validatePhoneFormat(countryCode: "+33", phone: "٠٦١٢٣٤٥٦٧٨"), "+33612345678")
        XCTAssertEqual(Utils.validatePhoneFormat(countryCode: "+33", phone: "0612345678"), "+33612345678")
    }
}
