import XCTest
import FirebaseFirestore
@testable import Axolotls

/// Tests for Models/UserProfile.swift: NotificationPreferences, UserProfile, UsernameClaim.
/// Exercises the initializers, encoding, decoding, equality and every CodingKey so the
/// compiler-generated Codable / Equatable code is covered too.
final class UserProfileTests: XCTestCase {

    // MARK: - Helpers

    private let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)

    private func makeProfile(
        id: String? = "u1",
        username: String = "anabella",
        displayName: String = "Anabella",
        createdAt: Date? = nil,
        prefs: NotificationPreferences = .default
    ) -> UserProfile {
        UserProfile(id: id, username: username, displayName: displayName,
                    createdAt: createdAt ?? fixedDate, notificationPreferences: prefs)
    }

    // MARK: - NotificationPreferences

    func testDefaultPreferencesAreAllOn() {
        let p = NotificationPreferences.default
        XCTAssertTrue(p.groupInviteNotificationsEnabled)
        XCTAssertTrue(p.photosAvailableNotificationsEnabled)
        XCTAssertTrue(p.questNotificationsEnabled)
    }

    func testNotificationPreferencesEquality() {
        let a = NotificationPreferences(groupInviteNotificationsEnabled: true,
                                        photosAvailableNotificationsEnabled: true,
                                        questNotificationsEnabled: true)
        XCTAssertEqual(a, .default)

        var b = a; b.groupInviteNotificationsEnabled = false
        var c = a; c.photosAvailableNotificationsEnabled = false
        var d = a; d.questNotificationsEnabled = false
        XCTAssertNotEqual(a, b)
        XCTAssertNotEqual(a, c)
        XCTAssertNotEqual(a, d)
    }

    func testNotificationPreferencesUseSnakeCaseKeysInFirestore() throws {
        let data = try Firestore.Encoder().encode(NotificationPreferences.default)
        XCTAssertEqual(Set(data.keys), [
            "group_invite_notifications_enabled",
            "photos_available_notifications_enabled",
            "quest_notifications_enabled"
        ])
        XCTAssertEqual(data["quest_notifications_enabled"] as? Bool, true)
    }

    func testNotificationPreferencesJSONRoundTrip() throws {
        let prefs = NotificationPreferences(groupInviteNotificationsEnabled: false,
                                            photosAvailableNotificationsEnabled: true,
                                            questNotificationsEnabled: false)
        let json = try JSONEncoder().encode(prefs)
        XCTAssertEqual(try JSONDecoder().decode(NotificationPreferences.self, from: json), prefs)
    }

    func testNotificationPreferencesDecodeFromSnakeCaseJSON() throws {
        let json = """
        {"group_invite_notifications_enabled": false,
         "photos_available_notifications_enabled": true,
         "quest_notifications_enabled": false}
        """.data(using: .utf8)!
        let prefs = try JSONDecoder().decode(NotificationPreferences.self, from: json)
        XCTAssertFalse(prefs.groupInviteNotificationsEnabled)
        XCTAssertTrue(prefs.photosAvailableNotificationsEnabled)
        XCTAssertFalse(prefs.questNotificationsEnabled)
    }

    func testNotificationPreferencesDecodingFailsWhenAFieldIsMissing() {
        let json = #"{"group_invite_notifications_enabled": true}"#.data(using: .utf8)!
        XCTAssertThrowsError(try JSONDecoder().decode(NotificationPreferences.self, from: json))
    }

    func testNotificationPreferencesCodingKeys() {
        typealias K = NotificationPreferences.CodingKeys
        let keys: [K] = [.groupInviteNotificationsEnabled, .photosAvailableNotificationsEnabled,
                         .questNotificationsEnabled]
        let names = ["group_invite_notifications_enabled",
                     "photos_available_notifications_enabled",
                     "quest_notifications_enabled"]
        XCTAssertEqual(keys.map { $0.rawValue }, names)
        XCTAssertEqual(keys.map { $0.stringValue }, names)
        XCTAssertTrue(keys.allSatisfy { $0.intValue == nil })
        XCTAssertEqual(K(rawValue: "quest_notifications_enabled"), .questNotificationsEnabled)
        XCTAssertNil(K(rawValue: "nope"))
        XCTAssertEqual(K(stringValue: "quest_notifications_enabled"), .questNotificationsEnabled)
        XCTAssertNil(K(stringValue: "nope"))
        XCTAssertNil(K(intValue: 0))
    }

    // MARK: - UserProfile

    func testUserProfileInitializerAndIdentity() {
        let profile = makeProfile()
        XCTAssertEqual(profile.id, "u1")
        XCTAssertEqual(profile.username, "anabella")
        XCTAssertEqual(profile.displayName, "Anabella")
        XCTAssertEqual(profile.createdAt, fixedDate)
        XCTAssertEqual(profile.notificationPreferences, .default)
    }

    func testUserProfileEncodesExpectedFields() throws {
        let data = try Firestore.Encoder().encode(makeProfile())
        XCTAssertEqual(data["username"] as? String, "anabella")
        XCTAssertEqual(data["display_name"] as? String, "Anabella")
        XCTAssertTrue(data["created_at"] is Timestamp)
        XCTAssertNotNil(data["notification_preferences"] as? [String: Any])
        XCTAssertNil(data["id"], "the document ID must not be stored as a field")
        XCTAssertNil(data["displayName"], "camelCase keys must not leak into Firestore")
    }

    func testUserProfileRoundTripThroughFirestore() throws {
        let original = makeProfile(prefs: NotificationPreferences(
            groupInviteNotificationsEnabled: false,
            photosAvailableNotificationsEnabled: true,
            questNotificationsEnabled: false))
        let data = try Firestore.Encoder().encode(original)
        let reference = Firestore.app.document("users/u1")      // no network call is made
        let decoded = try Firestore.Decoder().decode(UserProfile.self, from: data, in: reference)
        XCTAssertEqual(decoded, original)
        XCTAssertEqual(decoded.id, "u1")                        // filled in from the document reference
    }

    func testUserProfileDecodingFailsWhenAFieldIsMissing() {
        let reference = Firestore.app.document("users/u1")
        let incomplete: [String: Any] = ["username": "anabella"]
        XCTAssertThrowsError(try Firestore.Decoder().decode(UserProfile.self, from: incomplete, in: reference))
    }

    func testUserProfileEquality() {
        let base = makeProfile()
        XCTAssertEqual(base, makeProfile())
        XCTAssertNotEqual(base, makeProfile(id: "u2"))
        XCTAssertNotEqual(base, makeProfile(username: "other"))
        XCTAssertNotEqual(base, makeProfile(displayName: "Other"))
        XCTAssertNotEqual(base, makeProfile(createdAt: Date(timeIntervalSince1970: 1)))
        var changed = NotificationPreferences.default
        changed.questNotificationsEnabled = false
        XCTAssertNotEqual(base, makeProfile(prefs: changed))
    }

    func testUserProfileCodingKeys() {
        typealias K = UserProfile.CodingKeys
        let keys: [K] = [.id, .username, .displayName, .createdAt, .notificationPreferences]
        let names = ["id", "username", "display_name", "created_at", "notification_preferences"]
        XCTAssertEqual(keys.map { $0.rawValue }, names)
        XCTAssertEqual(keys.map { $0.stringValue }, names)
        XCTAssertTrue(keys.allSatisfy { $0.intValue == nil })
        XCTAssertEqual(K(rawValue: "display_name"), .displayName)
        XCTAssertNil(K(rawValue: "displayName"))
        XCTAssertEqual(K(stringValue: "created_at"), .createdAt)
        XCTAssertNil(K(stringValue: "nope"))
        XCTAssertNil(K(intValue: 3))
    }

    // MARK: - UsernameClaim

    func testUsernameClaimEncodesUserId() throws {
        let data = try Firestore.Encoder().encode(UsernameClaim(userId: "u1"))
        XCTAssertEqual(data["user_id"] as? String, "u1")
        XCTAssertNil(data["userId"])
    }

    func testUsernameClaimRoundTrip() throws {
        let json = try JSONEncoder().encode(UsernameClaim(userId: "u1"))
        XCTAssertEqual(try JSONDecoder().decode(UsernameClaim.self, from: json).userId, "u1")

        let data = try Firestore.Encoder().encode(UsernameClaim(userId: "u2"))
        XCTAssertEqual(try Firestore.Decoder().decode(UsernameClaim.self, from: data).userId, "u2")
    }

    func testUsernameClaimDecodingFailsWithoutUserId() {
        XCTAssertThrowsError(try JSONDecoder().decode(UsernameClaim.self, from: Data("{}".utf8)))
    }

    func testUsernameClaimCodingKeys() {
        typealias K = UsernameClaim.CodingKeys
        XCTAssertEqual(K.userId.rawValue, "user_id")
        XCTAssertEqual(K.userId.stringValue, "user_id")
        XCTAssertNil(K.userId.intValue)
        XCTAssertEqual(K(rawValue: "user_id"), .userId)
        XCTAssertNil(K(rawValue: "userId"))
        XCTAssertEqual(K(stringValue: "user_id"), .userId)
        XCTAssertNil(K(stringValue: "nope"))
        XCTAssertNil(K(intValue: 0))
    }
}
