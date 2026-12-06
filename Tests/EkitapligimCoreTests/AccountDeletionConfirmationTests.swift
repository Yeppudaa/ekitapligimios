import XCTest
@testable import EkitapligimCore

final class AccountDeletionConfirmationTests: XCTestCase {
    func testSubmissionDistinguishesPasswordAndSessionFailures() throws {
        let required = try JSONDecoder().decode(APIErrorEnvelope.self, from: Data(
            #"{"errors":[{"code":"current_password_required","message":"Required"}]}"#.utf8
        ))
        let invalid = try JSONDecoder().decode(APIErrorEnvelope.self, from: Data(
            #"{"errors":[{"code":"current_password_invalid","message":"Invalid"}]}"#.utf8
        ))
        XCTAssertEqual(AccountDeletionConfirmation.failureMessage(for: APIClientError.httpStatus(400, required)),
                       L10n.deleteAccountPasswordRequired)
        XCTAssertEqual(AccountDeletionConfirmation.failureMessage(for: APIClientError.httpStatus(403, invalid)),
                       L10n.deleteAccountPasswordInvalid)
        XCTAssertEqual(AccountDeletionConfirmation.failureMessage(for: APIClientError.httpStatus(401, nil)),
                       L10n.deleteAccountSignInRequired)
        XCTAssertEqual(AccountDeletionConfirmation.failureMessage(for: APIClientError.httpStatus(500, nil)),
                       L10n.deleteAccountSubmitFailed)
    }
    func testTurkishAndLatinSpellingsAreAccepted() {
        for input in ["SİL", "SIL", "sil", "Sil", "sİl", "sıl", " SİL "] {
            XCTAssertTrue(AccountDeletionConfirmation.isConfirmed(input), input)
        }
    }

    func testOtherWordsAreRejected() {
        for input in ["", "SI", "SILL", "SİLİN", "DELETE", "S I L"] {
            XCTAssertFalse(AccountDeletionConfirmation.isConfirmed(input), input)
        }
    }
}
