import XCTest
@testable import Axolotls

@MainActor
final class SignUpViewModelTests: XCTestCase {

    private func makeSUT(error: Error? = nil) -> (SignUpViewModel, MockAccountService) {
        let mock = MockAccountService()
        mock.errorToThrow = error
        return (SignUpViewModel(service: mock), mock)
    }

    private func fill(_ vm: SignUpViewModel) {
        vm.displayName = "  Ana  "
        vm.username = " ana_b "
        vm.email = " ana@x.com "
        vm.password = "secret1"
    }

    // MARK: - canSubmit

    func testInitialStateIsIdleAndCannotSubmit() {
        let (vm, _) = makeSUT()
        XCTAssertFalse(vm.canSubmit)
        XCTAssertFalse(vm.isWorking)
        XCTAssertNil(vm.errorMessage)
    }

    func testCanSubmitWhenEverythingIsFilled() {
        let (vm, _) = makeSUT()
        fill(vm)
        XCTAssertTrue(vm.canSubmit)
    }

    func testCannotSubmitWithBlankDisplayName() {
        let (vm, _) = makeSUT()
        fill(vm); vm.displayName = "   "
        XCTAssertFalse(vm.canSubmit)
    }

    func testCannotSubmitWithBlankUsername() {
        let (vm, _) = makeSUT()
        fill(vm); vm.username = "   "
        XCTAssertFalse(vm.canSubmit)
    }

    func testCannotSubmitWithBlankEmail() {
        let (vm, _) = makeSUT()
        fill(vm); vm.email = "   "
        XCTAssertFalse(vm.canSubmit)
    }

    func testCannotSubmitWithShortPassword() {
        let (vm, _) = makeSUT()
        fill(vm); vm.password = "12345"
        XCTAssertFalse(vm.canSubmit)
    }

    func testSixCharacterPasswordIsAllowed() {
        let (vm, _) = makeSUT()
        fill(vm); vm.password = "123456"
        XCTAssertTrue(vm.canSubmit)
    }

    // MARK: - submit

    func testSubmitWithIncompleteFormShowsErrorAndSkipsService() async {
        let (vm, mock) = makeSUT()
        await vm.submit()
        XCTAssertEqual(vm.errorMessage,
                       "Please complete all fields. Your password must contain at least 6 characters.")
        XCTAssertTrue(mock.calls.isEmpty)
        XCTAssertFalse(vm.isWorking)
    }

    func testSubmitSendsTrimmedValuesToService() async {
        let (vm, mock) = makeSUT()
        fill(vm)
        await vm.submit()
        XCTAssertEqual(mock.calls, [.signUp(email: "ana@x.com", username: "ana_b", displayName: "Ana")])
        XCTAssertNil(vm.errorMessage)
        XCTAssertFalse(vm.isWorking)
    }

    func testSubmitFailureShowsServiceError() async {
        let (vm, mock) = makeSUT(error: AccountError.usernameTaken)
        fill(vm)
        await vm.submit()
        XCTAssertEqual(mock.calls.count, 1)
        XCTAssertEqual(vm.errorMessage, "That username is already taken.")
        XCTAssertFalse(vm.isWorking)
    }

    func testSuccessfulSubmitClearsEarlierError() async {
        let (vm, mock) = makeSUT()
        await vm.submit()                       // incomplete form -> error
        XCTAssertNotNil(vm.errorMessage)
        fill(vm)
        await vm.submit()                       // now succeeds
        XCTAssertNil(vm.errorMessage)
        XCTAssertEqual(mock.calls.count, 1)
    }
}
