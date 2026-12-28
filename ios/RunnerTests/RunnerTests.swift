import DeclaredAgeRange
import XCTest

@testable import Runner

private struct FakeAgeSource: AgeSource {
  var required: Result<Bool, Error> = .success(true)
  var shared: Result<(lower: Int?, upper: Int?)?, Error> = .success(nil)

  func isRequired() async throws -> Bool { try required.get() }
  func bounds() async throws -> (lower: Int?, upper: Int?)? { try shared.get() }
}

class AgeCheckTests: XCTestCase {
  private func reply(_ source: FakeAgeSource) async -> NSDictionary {
    await AgeCheck.reply(from: source) as NSDictionary
  }

  func testSharesTheBounds() async {
    let answer = await reply(FakeAgeSource(shared: .success((13, 15))))
    XCTAssertEqual(answer, ["status": "shared", "lower": 13, "upper": 15])
  }

  func testLeavesOutABoundAppleDoesNotGive() async {
    let adult = await reply(FakeAgeSource(shared: .success((18, nil))))
    XCTAssertEqual(adult, ["status": "shared", "lower": 18])
    let child = await reply(FakeAgeSource(shared: .success((nil, 12))))
    XCTAssertEqual(child, ["status": "shared", "upper": 12])
  }

  /// The bounds would answer, so this fails if they are requested.
  func testWhereNoLawAppliesNothingIsRequested() async {
    let answer = await reply(
      FakeAgeSource(required: .success(false), shared: .success((18, nil))))
    XCTAssertEqual(answer, ["status": "notApplicable"])
  }

  func testARefusalIsDeclined() async {
    let answer = await reply(FakeAgeSource(shared: .success(nil)))
    XCTAssertEqual(answer, ["status": "declined"])
  }

  func testTheFolderIsLeftOutOfBackups() throws {
    let folder = try AgeCheck.noBackupFolder()
    XCTAssertTrue(FileManager.default.fileExists(atPath: folder.path))
    let values = try folder.resourceValues(forKeys: [.isExcludedFromBackupKey])
    XCTAssertEqual(values.isExcludedFromBackup, true)
  }

  func testAnErrorInEitherStepIsUnavailable() async {
    let first = await reply(FakeAgeSource(required: .failure(AgeSourceUnavailable())))
    XCTAssertEqual(first, ["status": "unavailable"])
    let second = await reply(FakeAgeSource(shared: .failure(AgeSourceUnavailable())))
    XCTAssertEqual(second, ["status": "unavailable"])
  }

  /// Apple throws this when the person was asked and did not share.
  func testNotAvailableFromTheRequestIsDeclined() async throws {
    guard #available(iOS 26.0, *) else { throw XCTSkip("needs iOS 26") }
    let answer = await reply(
      FakeAgeSource(shared: .failure(AgeRangeService.Error.notAvailable)))
    XCTAssertEqual(answer, ["status": "declined"])
  }

  /// declinedOnboarding is new in iOS 27. This SDK cannot create it, so the
  /// name is tested, and that Apple's errors print as their case names.
  func testADismissedOnboardingSheetCountsAsARefusal() throws {
    XCTAssertTrue(AgeCheck.isRefusal(named: "declinedOnboarding"))
    XCTAssertFalse(AgeCheck.isRefusal(named: "network"))
    XCTAssertFalse(AgeCheck.isRefusal(named: "invalidAccount"))
    guard #available(iOS 26.0, *) else { throw XCTSkip("needs iOS 26") }
    XCTAssertEqual(String(describing: AgeRangeService.Error.notAvailable), "notAvailable")
  }

  func testOtherRequestErrorsAreUnavailable() async throws {
    let offline = await reply(
      FakeAgeSource(shared: .failure(URLError(.notConnectedToInternet))))
    XCTAssertEqual(offline, ["status": "unavailable"])
    guard #available(iOS 26.0, *) else { throw XCTSkip("needs iOS 26") }
    let invalid = await reply(
      FakeAgeSource(shared: .failure(AgeRangeService.Error.invalidRequest)))
    XCTAssertEqual(invalid, ["status": "unavailable"])
  }

  /// Nobody has been asked anything at this step.
  func testNotAvailableBeforeTheRequestIsUnavailable() async throws {
    guard #available(iOS 26.0, *) else { throw XCTSkip("needs iOS 26") }
    let answer = await reply(
      FakeAgeSource(required: .failure(AgeRangeService.Error.notAvailable)))
    XCTAssertEqual(answer, ["status": "unavailable"])
  }
}
