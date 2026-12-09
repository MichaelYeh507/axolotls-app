//
//  GroupRevealViewModel.swift
//  Axolotls
//
//  Created by Lily Beerhalter on 11/6/26.
//

import Foundation
import Observation

//where the reveal popup can send you
enum RevealRoute: Hashable {
    case guessPhotoTakers(groupID: String)
    case album(groupID: String)
}

@MainActor
@Observable
final class GroupRevealViewModel {
    //group whose popup is showing, or nil when hidden
    private(set) var readyGroup: Group?

    private let store: RevealSeenStore
    private let now: () -> Date
    private let sleep: (TimeInterval) async throws -> Void

    /// `sleep` waits that many seconds; tests pass a fake so they don't really wait.
    init(store: RevealSeenStore? = nil, now: @escaping () -> Date = Date.init,
         sleep: @escaping (TimeInterval) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }) {
        self.store = store ?? FileRevealSeenStore()
        self.now = now
        self.sleep = sleep
    }

    //shows the popup if one of these groups has ended and hasn't been revealed yet.
    //It's marked seen as soon as it shows, so closing the app doesn't bring it back.
    func check(_ groups: [Group]) {
        guard readyGroup == nil,
              let group = GroupReveal.nextReady(in: groups, at: now(), store: store),
              let id = group.id else { return }
        store.markSeen(groupID: id)
        readyGroup = group
    }

    //keeps  popup on time while the app is open: sleeps until the next
    //group ends, then checks again. Cancelled automatically by .task.
    func watch(_ groups: [Group]) async {
        check(groups)
        while let next = GroupReveal.nextRevealTime(in: groups, after: now()) {
            let wait = next.timeIntervalSince(now())
            do {
                try await sleep(max(wait, 0) + 0.5)
            } catch {
                return // view went away
            }
            check(groups)
        }
    }

    //"Guess the Photo Takers" tapped
    func guessTapped() -> RevealRoute? {
        guard let id = dismissPopup() else { return nil }
        return .guessPhotoTakers(groupID: id)
    }

    //"Reveal the Album" tapped
    func revealAlbumTapped() -> RevealRoute? {
        guard let id = dismissPopup() else { return nil }
        return .album(groupID: id)
    }

    //X tapped: just close the popup without going anywhere
    func closeTapped() {
        _ = dismissPopup()
    }

    //hides the popup (it was already marked seen when it appeared)
    private func dismissPopup() -> String? {
        guard let id = readyGroup?.id else { return nil }
        readyGroup = nil
        return id
    }
}
