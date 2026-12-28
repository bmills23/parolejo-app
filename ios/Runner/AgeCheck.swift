import DeclaredAgeRange
import Flutter
import UIKit

/// What the check needs from the system, so tests can stand in for Apple.
protocol AgeSource {
  /// Whether a law requires this person to share their age range here.
  func isRequired() async throws -> Bool
  /// The shared bounds, or nil when the person refused.
  func bounds() async throws -> (lower: Int?, upper: Int?)?
}

struct AgeSourceUnavailable: Error {}

/// Asks Apple for the user's age range, only where Apple says it is required.
/// The Dart side is lib/age/age_check.dart. Never save or log a reply.
///
/// https://developer.apple.com/documentation/declaredagerange (read 2026-12-28)
enum AgeCheck {
  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.bryanmills.parolejo/age_check", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "folder":
        result(try? noBackupFolder().path)
      case "ask":
        Task { @MainActor in
          result(await reply(from: AppleAgeSource()))
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// A folder that iCloud and computer backups leave out.
  static func noBackupFolder() throws -> URL {
    let support = try FileManager.default.url(
      for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
    var folder = support.appendingPathComponent("NoBackup", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try folder.setResourceValues(values)
    return folder
  }

  /// Errors Apple's request throws when the person was prompted and did not
  /// share. declinedOnboarding is new in iOS 27 and missing from this SDK, so
  /// the cases are matched by name.
  ///
  /// https://developer.apple.com/documentation/declaredagerange/agerangeservice/error
  /// (read 2026-12-28)
  static func isRefusal(named name: String) -> Bool {
    name == "notAvailable" || name == "declinedOnboarding"
  }

  private static func isRefusal(_ error: Error) -> Bool {
    guard #available(iOS 26.0, *), let error = error as? AgeRangeService.Error else { return false }
    return isRefusal(named: String(describing: error))
  }

  static func reply(from source: AgeSource) async -> [String: Any] {
    do {
      guard try await source.isRequired() else { return ["status": "notApplicable"] }
      let shared: (lower: Int?, upper: Int?)?
      do {
        shared = try await source.bounds()
      } catch where isRefusal(error) {
        // Only the request: before it, nobody has been asked anything.
        shared = nil
      }
      guard let bounds = shared else { return ["status": "declined"] }
      var reply: [String: Any] = ["status": "shared"]
      reply["lower"] = bounds.lower
      reply["upper"] = bounds.upper
      return reply
    } catch {
      return ["status": "unavailable"]
    }
  }
}

struct AppleAgeSource: AgeSource {
  func isRequired() async throws -> Bool {
    if #available(iOS 26.4, *) {
      return try await AgeRangeService.shared.requiredRegulatoryFeatures
        .contains(.declaredAgeRangeRequired)
    }
    if #available(iOS 26.2, *) {
      return try await AgeRangeService.shared.isEligibleForAgeFeatures
    }
    // Older systems cannot say whether a law applies.
    throw AgeSourceUnavailable()
  }

  @MainActor
  func bounds() async throws -> (lower: Int?, upper: Int?)? {
    guard #available(iOS 26.2, *), let screen = Self.topScreen() else {
      throw AgeSourceUnavailable()
    }
    // The same bands as Google Play's defaults: 0-12, 13-15, 16-17, 18+.
    switch try await AgeRangeService.shared.requestAgeRange(ageGates: 13, 16, 18, in: screen) {
    case .sharing(let range):
      return (range.lowerBound, range.upperBound)
    case .declinedSharing:
      return nil
    @unknown default:
      throw AgeSourceUnavailable()
    }
  }

  @MainActor
  private static func topScreen() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let windows = scenes.flatMap { $0.windows }
    var top = (windows.first { $0.isKeyWindow } ?? windows.first)?.rootViewController
    while let next = top?.presentedViewController { top = next }
    return top
  }
}
