import XCTest
@testable import Axolotls

@MainActor
final class SignInViewModelTests: XCTestCase {

    private func makeSUT(error: Error? = nil) -> (SignInViewModel, MockAccountService) {
        let mock = MockAccountService()
        mock.errorToThrow = error
        return (SignInViewModel(service: mock), mock)
    }

    // MARK: - canSignIn

    func testInitialStateIsIdle() {
        let (vm, _) = makeSUT()
        XCTAssertFalse(vm.canSignIn)
        XCTAssertFalse(vm.isWorking)
        XCTAssertNil(vm.errorMessage)
        XCTAssertNil(vm.infoMessage)
    }

    func testCanSignInNeedsEmailAndPassword() {
        let (vm, _) = makeSUT()
        vm.email = "a@b.com"
        XCTAssertFalse(vm.canSignIn)            // no password
        vm.password = "pw"
        XCTAssertTrue(vm.canSignIn)
        vm.email = "   "
        XCTAssertFalse(vm.canSignIn)            // blank email
    }

    // MARK: - signIn

    func testSignInSendsTrimmedEmail() async {
        let (vm, mock) = makeSUT()
        vm.email = " a@b.com "; vm.password = "pw"
        await vm.signIn()
        XCTAssertEqual(mock.calls, [.signIn(email: "a@b.com")])
        XCTAssertNil(vm.errorMessage)
        XCTAssertFalse(vm.isWorking)
    }

    func testSignInFailureShowsError() async {
        let (vm, _) = makeSUT(error: TestError())
        vm.email = "a@b.com"; vm.password = "pw"
        await vm.signIn()
        XCTAssertEqual(vm.errorMessage, "boom")
        XCTAssertFalse(vm.isWorking)
    }

    func testSignInClearsEarlierMessages() async {
        let (vm, _) = makeSUT()
        vm.email = "a@b.com"
        await vm.resetPassword()                // sets infoMessage
        XCTAssertNotNil(vm.infoMessage)
        vm.password = "pw"
        await vm.signIn()
        XCTAssertNil(vm.infoMessage)
        XCTAssertNil(vm.errorMessage)
    }

    // MARK: - resetPassword

    func testResetPasswordRequiresEmail() async {
        let (vm, mock) = makeSUT()
        vm.email = "   "
        await vm.resetPassword()
        XCTAssertEqual(vm.errorMessage, "Please enter your email address.")
        XCTAssertNil(vm.infoMessage)
        XCTAssertTrue(mock.calls.isEmpty)
    }

    func testResetPasswordSuccessShowsInfo() async {
        let (vm, mock) = makeSUT()
        vm.email = " a@b.com "
        await vm.resetPassword()
        XCTAssertEqual(mock.calls, [.sendPasswordReset(email: "a@b.com")])
        XCTAssertEqual(vm.infoMessage, "Password reset email sent.")
        XCTAssertNil(vm.errorMessage)
        XCTAssertFalse(vm.isWorking)
    }

    func testResetPasswordFailureShowsErrorNotInfo() async {
        let (vm, _) = makeSUT(error: TestError())
        vm.email = "a@b.com"
        await vm.resetPassword()
        XCTAssertEqual(vm.errorMessage, "boom")
        XCTAssertNil(vm.infoMessage)
        XCTAssertFalse(vm.isWorking)
    }
}
