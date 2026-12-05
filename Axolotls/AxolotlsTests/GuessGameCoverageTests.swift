//
//  GuessGameCoverageTests.swift
//  AxolotlsTests
//
//  The "guess the photo taker" rules (GuessGame) and the parts of GuessGameViewModel
//  the live-game tests don't reach: the lobby, starting, errors, the finish mark and
//  photo preloading. Firebase and Gemini are never called; everything uses fakes.
//

import Foundation
import Testing
import UIKit
@testable import Axolotls

private let gameStart = Date(timeIntervalSince1970: 1_800_000_000)

private struct GameTestError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

private func photo(_ id: String?, by photographer: String, asset: String? = nil) -> GroupPhoto {
    GroupPhoto(id: id, photoAsset: asset ?? "\(id ?? "x").jpg", groupId: "g",
               photographerId: photographer, capturedAt: gameStart)
}

private func players(_ ids: [String]) -> [GamePlayer] {
    ids.map { GamePlayer(id: $0, name: $0.capitalized) }
}

/// Seeded generator (SplitMix64), so shuffles are repeatable. A generator that always
/// returns the same number can make `shuffled(using:)` loop forever, so don't use one.
private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64 = 42) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

// MARK: - GuessGame

struct GuessGameRulesTests {
    @Test func usesAtMostTenPhotos() {
        let photos = (0..<14).map { photo("p\($0)", by: "amy") }
        var generator = SeededGenerator()
        let game = GuessGame(photos: photos, players: players(["amy", "ben"]), using: &generator)
        #expect(game.rounds.count == GuessGame.maxRounds)
    }

    @Test func usesEveryPhotoWhenThereAreFewerThanTen() {
        let game = GuessGame(photos: [photo("p0", by: "amy"), photo("p1", by: "ben")],
                             players: players(["amy", "ben"]))
        #expect(game.rounds.count == 2)
        #expect(!game.isEmpty)
    }

    @Test func noPhotosMeansAnEmptyFinishedGame() {
        let game = GuessGame(photos: [], players: players(["amy"]))
        #expect(game.isEmpty)
        #expect(game.isFinished)
        #expect(game.current == nil)
        #expect(game.roundNumber == 0)
        #expect(game.score == 0)
    }

    @Test func smallGroupsShowEveryPlayer() {
        let everyone = players(["amy", "ben", "cat"])
        let game = GuessGame(photos: [photo("p0", by: "ben")], players: everyone)
        #expect(game.rounds[0].choices == everyone)
    }

    @Test func bigGroupsShowSixChoicesIncludingTheAnswerInOriginalOrder() {
        let everyone = players(["a", "b", "c", "d", "e", "f", "g", "h"])
        var generator = SeededGenerator()
        let game = GuessGame(photos: [photo("p0", by: "h")], players: everyone, using: &generator)
        let choices = game.rounds[0].choices

        #expect(choices.count == GuessGame.maxChoices)
        #expect(choices.contains { $0.id == "h" })
        // Same relative order as the full list, so the answer's position gives nothing away.
        let positions = choices.map { choice in everyone.firstIndex(of: choice)! }
        #expect(positions == positions.sorted())
    }

    @Test func playingThroughScoresCorrectGuesses() {
        var game = GuessGame(photos: [photo("p0", by: "amy")], players: players(["amy", "ben"]))
        #expect(game.roundNumber == 1)
        #expect(game.current?.hasGuessed == false)

        game.next()                          // can't skip before guessing
        #expect(game.roundNumber == 1)

        game.guess("amy")
        game.guess("ben")                    // only the first guess counts
        #expect(game.current?.guessedPlayerId == "amy")
        #expect(game.current?.isCorrect == true)
        #expect(game.score == 1)

        game.next()
        #expect(game.isFinished)
        #expect(game.current == nil)
        #expect(game.roundNumber == 1)

        game.guess("ben")                    // ignored once finished
        game.next()
        #expect(game.score == 1)
    }

    @Test func wrongGuessDoesNotScore() {
        var game = GuessGame(photos: [photo("p0", by: "amy")], players: players(["amy", "ben"]))
        game.guess("ben")
        #expect(game.current?.isCorrect == false)
        #expect(game.score == 0)
    }

    @Test func roundIdFallsBackToTheStoragePath() {
        let saved = GuessRound(photo: photo("p0", by: "amy"), choices: [])
        let unsaved = GuessRound(photo: photo(nil, by: "amy", asset: "groups/g/photos/new.jpg"), choices: [])
        #expect(saved.id == "p0")
        #expect(unsaved.id == "groups/g/photos/new.jpg")
        #expect(unsaved.answerId == "amy")
        #expect(!unsaved.hasGuessed)
    }
}

// MARK: - Fakes

private final class GameClock {
    var date: Date
    init(_ date: Date) { self.date = date }
}

/// Photos "p0" (taken by ben, has image data) and "p1" (taken by amy, download fails).
private struct GamePhotos: GroupPhotoReading {
    enum Behavior { case normal, empty, fail, cancel, cancelThenFail }
    var behavior: Behavior = .normal

    func photos(inGroup groupId: String) async throws -> [GroupPhoto] {
        switch behavior {
        case .normal: return [photo("p0", by: "ben"), photo("p1", by: "amy")]
        case .empty: return []
        case .fail: throw GameTestError(message: "Photos failed")
        case .cancel: throw CancellationError()
        case .cancelThenFail:
            withUnsafeCurrentTask { $0?.cancel() }
            throw GameTestError(message: "Too late")
        }
    }

    func imageData(for photo: GroupPhoto, maxSize: Int64) async throws -> Data {
        guard photo.id == "p0" else { throw GameTestError(message: "Download failed") }
        return gamePNG()
    }
}

private func gamePNG() -> Data {
    UIGraphicsImageRenderer(size: CGSize(width: 2, height: 2)).pngData { context in
        UIColor.red.setFill()
        context.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
    }
}

@MainActor
private final class RecordingGameService: GameSessionServing {
    var sessionError: Error?
    var guessError: Error?
    var readyError: Error?
    var startError: Error?
    var submitError: Error?

    var readyCalls: [Bool] = []
    var startedRounds: [GameRoundPlan]?
    var startedAt: Date?
    var finishedCalls: [Date] = []

    func roster(groupId: String, photographerIds: Set<String>) async throws -> GameRoster {
        GameRoster(players: players(["amy", "ben"]))
    }
    func joinOrCreateSession(groupId: String, userId: String, now: Date) async throws -> String { "s" }
    func sessionUpdates(groupId: String, sessionId: String) -> AsyncThrowingStream<GameSession, Error> {
        let error = sessionError
        return AsyncThrowingStream { $0.finish(throwing: error) }
    }
    func guessUpdates(groupId: String, sessionId: String) -> AsyncThrowingStream<[PhotoGuess], Error> {
        let error = guessError
        return AsyncThrowingStream { $0.finish(throwing: error) }
    }
    func setReady(_ isReady: Bool, groupId: String, sessionId: String, userId: String) async throws {
        if let readyError { throw readyError }
        readyCalls.append(isReady)
    }
    func startGame(groupId: String, sessionId: String, userId: String,
                   rounds: [GameRoundPlan], startsAt: Date) async throws {
        if let startError { throw startError }
        startedRounds = rounds
        startedAt = startsAt
    }
    func submit(_ guess: PhotoGuess, groupId: String, sessionId: String) async throws {
        if let submitError { throw submitError }
    }
    func markFinished(groupId: String, sessionId: String, at date: Date) async throws {
        finishedCalls.append(date)
    }
}

private func session(_ status: GameStatus, ready: [String] = [], participants: [String] = [],
                     photoIds: [String] = [], startedAt: Date? = nil) -> GameSession {
    var session = GameSession(groupId: "g", hostId: "amy", createdAt: gameStart)
    session.id = "s"
    session.gameStatus = status
    session.readyIds = ready
    session.participantIds = participants
    session.rounds = photoIds.map { GameRoundPlan(photoId: $0, candidateIds: ["amy", "ben"]) }
    session.startedAt = startedAt
    return session
}

private func guess(_ user: String, round: Int, correct: Bool) -> PhotoGuess {
    PhotoGuess(gameSessionId: "s", userId: user, round: round, photoId: "p\(round)",
               selectedUserId: "ben", isCorrect: correct, answeredAt: gameStart)
}

/// Waits (briefly) for work started in a background Task.
@MainActor
private func eventually(_ condition: () -> Bool) async {
    for _ in 0..<200 where !condition() {
        try? await Task.sleep(for: .milliseconds(10))
    }
}

// MARK: - GuessGameViewModel

@MainActor
struct GuessGameViewModelCoverageTests {
    private let clock = GameClock(gameStart)

    private func makeViewModel(_ service: RecordingGameService,
                               photos: GamePhotos = GamePhotos()) -> GuessGameViewModel {
        GuessGameViewModel(groupId: "g", photoService: photos, gameService: service, now: { [clock] in clock.date })
    }

    /// Connects as "amy" (photos and roster loaded) and keeps the connection running.
    private func connect(_ viewModel: GuessGameViewModel) async -> Task<Void, Never> {
        let connection = Task { await viewModel.run(userId: "amy") }
        await eventually { !viewModel.players.isEmpty }
        return connection
    }

    // Loading

    @Test func photoLoadErrorShowsAsFailed() async {
        let viewModel = makeViewModel(RecordingGameService(), photos: GamePhotos(behavior: .fail))
        await viewModel.run(userId: "amy")
        #expect(viewModel.stage == .failed("Photos failed"))
    }

    @Test func cancelledLoadIsNotAnError() async {
        let viewModel = makeViewModel(RecordingGameService(), photos: GamePhotos(behavior: .cancel))
        await viewModel.run(userId: "amy")
        #expect(viewModel.stage == .loading)
    }

    @Test func errorAfterLeavingIsIgnored() async {
        let viewModel = makeViewModel(RecordingGameService(), photos: GamePhotos(behavior: .cancelThenFail))
        await Task { await viewModel.run(userId: "amy") }.value
        #expect(viewModel.stage == .loading)
    }

    @Test func lostSessionConnectionShowsAsFailed() async {
        let service = RecordingGameService()
        service.sessionError = GameTestError(message: "Session listener failed")
        let viewModel = makeViewModel(service)
        let connection = await connect(viewModel)
        await eventually { viewModel.stage != .loading }
        #expect(viewModel.stage == .failed("Session listener failed"))
        connection.cancel()
        await connection.value
    }

    @Test func lostGuessConnectionShowsAsFailed() async {
        let service = RecordingGameService()
        service.guessError = GameTestError(message: "Guess listener failed")
        let viewModel = makeViewModel(service)
        let connection = await connect(viewModel)
        await eventually { viewModel.stage != .loading }
        #expect(viewModel.stage == .failed("Guess listener failed"))
        connection.cancel()
        await connection.value
    }

    @Test func leavingStopsTheConnection() async {
        let viewModel = makeViewModel(RecordingGameService())
        let connection = await connect(viewModel)
        connection.cancel()
        await connection.value          // returns once the clock loop sees the cancel
        #expect(viewModel.userId == "amy")
    }
    // Lobby

    @Test func lobbyValuesBeforeSigningIn() {
        let viewModel = makeViewModel(RecordingGameService())
        #expect(!viewModel.isReady)
        #expect(!viewModel.canStart)
        #expect(viewModel.readyCount == 0)
        #expect(viewModel.readyPlayers.isEmpty)
        #expect(viewModel.roundCount == 0)
    }

    @Test func lobbyShowsWhoIsReady() async {
        let viewModel = makeViewModel(RecordingGameService())
        let connection = await connect(viewModel)
        defer { connection.cancel() }

        viewModel.receive(session: session(.lobby, ready: ["amy"]))

        #expect(viewModel.stage == .lobby)
        #expect(viewModel.isReady)
        #expect(viewModel.canStart)
        #expect(viewModel.readyCount == 1)
        #expect(viewModel.readyPlayers.map(\.id) == ["amy"])
    }

    @Test func lobbyWithoutASessionYet() async {
        let viewModel = makeViewModel(RecordingGameService())
        let connection = await connect(viewModel)
        defer { connection.cancel() }
        #expect(!viewModel.isReady)
        #expect(!viewModel.canStart)
    }

    @Test func toggleReadyFlipsTheCurrentState() async {
        let service = RecordingGameService()
        let viewModel = makeViewModel(service)
        let connection = await connect(viewModel)
        defer { connection.cancel() }

        await viewModel.toggleReady()                     // no session yet: nothing to do
        #expect(service.readyCalls.isEmpty)

        viewModel.receive(session: session(.lobby))
        await viewModel.toggleReady()
        viewModel.receive(session: session(.lobby, ready: ["amy"]))
        await viewModel.toggleReady()

        #expect(service.readyCalls == [true, false])
    }

    @Test func toggleReadyErrorIsShown() async {
        let service = RecordingGameService()
        service.readyError = GameTestError(message: "Ready failed")
        let viewModel = makeViewModel(service)
        let connection = await connect(viewModel)
        defer { connection.cancel() }

        viewModel.receive(session: session(.lobby))
        await viewModel.toggleReady()

        #expect(viewModel.actionError == "Ready failed")
    }

    @Test func startSendsARoundForEveryPhoto() async throws {
        let service = RecordingGameService()
        let viewModel = makeViewModel(service)
        let connection = await connect(viewModel)
        defer { connection.cancel() }

        viewModel.receive(session: session(.lobby, ready: ["amy"]))
        await viewModel.start()

        let rounds = try #require(service.startedRounds)
        #expect(Set(rounds.map(\.photoId)) == ["p0", "p1"])
        #expect(rounds.allSatisfy { $0.candidateIds.contains("amy") && $0.candidateIds.contains("ben") })
        #expect(service.startedAt == gameStart.addingTimeInterval(3))
        #expect(!viewModel.isStarting)
    }

    @Test func startDoesNothingUnlessReady() async {
        let service = RecordingGameService()
        let viewModel = makeViewModel(service)
        let connection = await connect(viewModel)
        defer { connection.cancel() }

        viewModel.receive(session: session(.lobby, ready: ["ben"]))
        await viewModel.start()

        #expect(service.startedRounds == nil)
    }

    @Test func startErrorIsShown() async {
        let service = RecordingGameService()
        service.startError = GameTestError(message: "Start failed")
        let viewModel = makeViewModel(service)
        let connection = await connect(viewModel)
        defer { connection.cancel() }

        viewModel.receive(session: session(.lobby, ready: ["amy"]))
        await viewModel.start()

        #expect(viewModel.actionError == "Start failed")
        #expect(!viewModel.isStarting)
    }

    @Test func leavingTheLobbyUnreadies() async {
        let service = RecordingGameService()
        let viewModel = makeViewModel(service)
        let connection = await connect(viewModel)
        defer { connection.cancel() }

        viewModel.receive(session: session(.lobby, ready: ["amy"]))
        viewModel.leaveLobby()
        await eventually { !service.readyCalls.isEmpty }

        #expect(service.readyCalls == [false])
    }

    @Test func leavingTheLobbyWhenNotReadyDoesNothing() async {
        let service = RecordingGameService()
        let viewModel = makeViewModel(service)
        let connection = await connect(viewModel)
        defer { connection.cancel() }

        viewModel.receive(session: session(.lobby))
        viewModel.leaveLobby()
        try? await Task.sleep(for: .milliseconds(50))

        #expect(service.readyCalls.isEmpty)
    }

    // Playing

    @Test func roundsPicksAndScores() async {
        let viewModel = makeViewModel(RecordingGameService())
        let connection = await connect(viewModel)
        defer { connection.cancel() }

        viewModel.receive(session: session(.playing, participants: ["amy", "ben"],
                                           photoIds: ["p0", "p1", "missing"], startedAt: gameStart))
        viewModel.receive(guesses: [
            guess("amy", round: 0, correct: true),
            guess("ben", round: 0, correct: true),
            guess("amy", round: 1, correct: true),
        ])

        #expect(viewModel.roundCount == 3)
        #expect(viewModel.round(at: 0)?.photo.id == "p0")
        #expect(viewModel.round(at: 0)?.choices.map(\.name) == ["Amy", "Ben"])
        #expect(viewModel.round(at: 2) == nil)        // photo no longer in the album
        #expect(viewModel.round(at: 9) == nil)        // no such round
        #expect(viewModel.pick(forRound: 0) == "ben")
        #expect(viewModel.pick(forRound: 2) == nil)
        #expect(viewModel.playersStillAnswering(round: 0) == 0)
        #expect(viewModel.playersStillAnswering(round: 1) == 1)
        #expect(viewModel.myScore(throughRound: 0) == 1)
        #expect(viewModel.myScore(throughRound: 1) == 2)
        #expect(viewModel.name(for: "zed") == "Unknown")
    }

    @Test func failedGuessCanBeRetried() async {
        let service = RecordingGameService()
        service.submitError = GameTestError(message: "Submit failed")
        let viewModel = makeViewModel(service)
        let connection = await connect(viewModel)
        defer { connection.cancel() }

        viewModel.receive(session: session(.playing, participants: ["amy", "ben"],
                                           photoIds: ["p0", "p1"], startedAt: gameStart))
        await viewModel.guess(GamePlayer(id: "ben", name: "Ben"))

        #expect(viewModel.actionError == "Submit failed")
        #expect(viewModel.pick(forRound: 0) == nil)
    }

    @Test func finishedGameIsMarkedOnce() async {
        let service = RecordingGameService()
        let viewModel = makeViewModel(service)
        let connection = await connect(viewModel)
        defer { connection.cancel() }

        viewModel.receive(session: session(.playing, participants: ["amy"], photoIds: ["p0"],
                                           startedAt: gameStart.addingTimeInterval(-600)))
        viewModel.tick()
        await eventually { !service.finishedCalls.isEmpty }
        viewModel.tick()
        try? await Task.sleep(for: .milliseconds(50))

        #expect(viewModel.stage == .finished)
        #expect(service.finishedCalls == [gameStart])
    }

    // Photos

    @Test func preloadsEveryRoundPhoto() async throws {
        let viewModel = makeViewModel(RecordingGameService())
        let connection = await connect(viewModel)
        defer { connection.cancel() }

        viewModel.receive(session: session(.playing, participants: ["amy"], photoIds: ["p0", "p1"],
                                           startedAt: gameStart))
        await viewModel.preloadImages()

        let loaded = try #require(viewModel.round(at: 0))
        let broken = try #require(viewModel.round(at: 1))
        #expect(viewModel.image(for: loaded) != nil)
        #expect(!viewModel.imageFailed(for: loaded))
        #expect(viewModel.image(for: broken) == nil)
        #expect(viewModel.imageFailed(for: broken))

        // Already loaded: nothing is downloaded again.
        await viewModel.loadImage(for: loaded.photo)
        #expect(viewModel.image(for: loaded) != nil)
    }
    @Test func preloadWithoutASessionLoadsNothing() async {
        let viewModel = makeViewModel(RecordingGameService())
        await viewModel.preloadImages()
        #expect(viewModel.images.isEmpty)
    }
}
