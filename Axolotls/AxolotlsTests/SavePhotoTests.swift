//
//  SavePhotoTests.swift
//  AxolotlsTests
//
//  The Save button in the full-screen photo viewer saves the original photo to Photos.
//

import Foundation
import Testing
@testable import Axolotls

private let now = Date(timeIntervalSince1970: 1_800_000_000)
private let photoBytes = Data([0xFF, 0xD8, 0xFF, 0xE0])   // stands in for a JPEG

private struct SaveTestError: Error {}

private struct FakePhotoReader: GroupPhotoReading {
    var downloadFails = false

    func photos(inGroup groupId: String) async throws -> [GroupPhoto] { [] }

    func imageData(for photo: GroupPhoto, maxSize: Int64) async throws -> Data {
        if downloadFails { throw SaveTestError() }
        return photoBytes
    }
}

private final class FakePhotoSaver: PhotoLibrarySaving {
    var errorToThrow: Error?
    private(set) var saved: [Data] = []
    private(set) var attempts = 0

    func save(imageData: Data) async throws {
        attempts += 1
        if let errorToThrow { throw errorToThrow }
        saved.append(imageData)
    }
}

@MainActor
struct SavePhotoTests {
    private let photo = GroupPhoto(id: "p1", photoAsset: "p1.jpg", groupId: "g",
                                   photographerId: "amy", capturedAt: now)

    private func makeViewModel(revealed: Bool = true, downloadFails: Bool = false,
                               saver: FakePhotoSaver) -> GroupGalleryViewModel {
        let revealAt = revealed ? now.addingTimeInterval(-60) : now.addingTimeInterval(3600)
        let group = Group(id: "g", name: "Trip", description: "", mode: "party",
                          createdAt: now.addingTimeInterval(-86_400), revealAt: revealAt, joinCode: "ABC234")
        return GroupGalleryViewModel(group: group,
                                     photoService: FakePhotoReader(downloadFails: downloadFails),
                                     photoSaver: saver, now: { now })
    }

    @Test func savesTheOriginalPhotoToPhotos() async {
        let saver = FakePhotoSaver()
        let result = await makeViewModel(saver: saver).saveToPhotos(photo)

        #expect(result == .saved)
        #expect(saver.saved == [photoBytes])   // the downloaded file itself, not a re-compressed copy
    }

    @Test func deniedPhotosAccessIsReported() async {
        let saver = FakePhotoSaver()
        saver.errorToThrow = PhotoSaveError.notAllowed

        #expect(await makeViewModel(saver: saver).saveToPhotos(photo) == .notAllowed)
    }

    @Test func otherSaveErrorsAreReportedAsFailed() async {
        let saver = FakePhotoSaver()
        saver.errorToThrow = SaveTestError()

        #expect(await makeViewModel(saver: saver).saveToPhotos(photo) == .failed)
    }

    @Test func failedDownloadDoesNotSaveAnything() async {
        let saver = FakePhotoSaver()
        let result = await makeViewModel(downloadFails: true, saver: saver).saveToPhotos(photo)

        #expect(result == .failed)
        #expect(saver.saved.isEmpty)
    }

    @Test func lockedAlbumCannotBeSaved() async {
        let saver = FakePhotoSaver()
        let result = await makeViewModel(revealed: false, saver: saver).saveToPhotos(photo)

        #expect(result == .locked)
        #expect(saver.saved.isEmpty)
    }

    @Test(arguments: [
        (GroupGalleryViewModel.SaveResult.saved, "Saved to Photos"),
        (.notAllowed, "Allow Afterglow to add photos in Settings to save."),
        (.failed, "Couldn't save this photo. Try again."),
        (.locked, "Photos can be saved once the album is revealed."),
    ])
    func eachResultHasAMessage(_ result: GroupGalleryViewModel.SaveResult, _ message: String) {
        #expect(result.message == message)
    }
}

// MARK: - Saving several selected photos

private struct PickyPhotoReader: GroupPhotoReading {
    let failingIDs: Set<String>

    func photos(inGroup groupId: String) async throws -> [GroupPhoto] { [] }

    func imageData(for photo: GroupPhoto, maxSize: Int64) async throws -> Data {
        if failingIDs.contains(photo.id ?? "") { throw SaveTestError() }
        return Data((photo.id ?? "").utf8)
    }
}

@MainActor
struct SaveSelectedPhotosTests {
    private func photos(_ ids: String...) -> [GroupPhoto] {
        ids.map { GroupPhoto(id: $0, photoAsset: "\($0).jpg", groupId: "g", photographerId: "amy", capturedAt: now) }
    }

    private func makeViewModel(revealed: Bool = true, failingIDs: Set<String> = [],
                               saver: FakePhotoSaver) -> GroupGalleryViewModel {
        let revealAt = revealed ? now.addingTimeInterval(-60) : now.addingTimeInterval(3600)
        let group = Group(id: "g", name: "Trip", description: "", mode: "party",
                          createdAt: now.addingTimeInterval(-86_400), revealAt: revealAt, joinCode: "ABC234")
        return GroupGalleryViewModel(group: group, photoService: PickyPhotoReader(failingIDs: failingIDs),
                                     photoSaver: saver, now: { now })
    }

    @Test func savesEverySelectedPhotoInOrder() async {
        let saver = FakePhotoSaver()
        let result = await makeViewModel(saver: saver).saveToPhotos(photos("a", "b", "c"))

        #expect(result == .saved(count: 3))
        #expect(saver.saved == [Data("a".utf8), Data("b".utf8), Data("c".utf8)])
    }

    @Test func somePhotosFailingIsReportedAsPartlySaved() async {
        let saver = FakePhotoSaver()
        let result = await makeViewModel(failingIDs: ["b"], saver: saver).saveToPhotos(photos("a", "b", "c"))

        #expect(result == .partlySaved(saved: 2, total: 3))
        #expect(saver.saved.count == 2)
    }

    @Test func everyPhotoFailingIsReportedAsFailed() async {
        let saver = FakePhotoSaver()
        let result = await makeViewModel(failingIDs: ["a", "b"], saver: saver).saveToPhotos(photos("a", "b"))

        #expect(result == .failed)
    }

    @Test func deniedAccessStopsAfterTheFirstTry() async {
        let saver = FakePhotoSaver()
        saver.errorToThrow = PhotoSaveError.notAllowed
        let result = await makeViewModel(saver: saver).saveToPhotos(photos("a", "b", "c"))

        #expect(result == .notAllowed)
        #expect(saver.attempts == 1)    // doesn't ask three times
    }

    @Test func lockedAlbumSavesNothing() async {
        let saver = FakePhotoSaver()
        let result = await makeViewModel(revealed: false, saver: saver).saveToPhotos(photos("a", "b"))

        #expect(result == .locked)
        #expect(saver.attempts == 0)
    }

    @Test func nothingSelectedSavesNothing() async {
        let saver = FakePhotoSaver()
        #expect(await makeViewModel(saver: saver).saveToPhotos([GroupPhoto]()) == .saved(count: 0))
        #expect(saver.attempts == 0)
    }

    @Test(arguments: [
        (GroupGalleryViewModel.MultiSaveResult.saved(count: 1), "Saved 1 photo to Photos"),
        (.saved(count: 4), "Saved 4 photos to Photos"),
        (.partlySaved(saved: 2, total: 3), "Saved 2 of 3 photos. 1 couldn't be saved."),
        (.notAllowed, "Allow Afterglow to add photos in Settings to save."),
        (.failed, "Couldn't save these photos. Try again."),
        (.locked, "Photos can be saved once the album is revealed."),
    ])
    func eachResultHasAMessage(_ result: GroupGalleryViewModel.MultiSaveResult, _ message: String) {
        #expect(result.message == message)
    }
}
