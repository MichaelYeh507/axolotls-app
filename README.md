# Axolotls (Team 2): iOS app

*Snap a memory. Reveal it later.* Everyone in a group takes photos during an event.
The photos stay hidden until the event ends, and then the group plays "Guess the
Photo Taker" with them. On the phone the app is called **Afterglow**.

Team: Lily Beerhalter, Anabella Chyan, Stephanie Reed, Michael Yeh.

## Running the app

1. Use **Xcode 26.5 or later** (the deployment target is iOS 26.5).
2. Open `Axolotls/Axolotls.xcodeproj`. Xcode downloads the Firebase packages the first time, which takes a minute or two.
3. Pick an iPhone simulator and press **Run** (⌘R).
4. Tap **Get Started** to make an account (email and password), or sign in.

On a real iPhone, choose your own team under *Signing & Capabilities* first.

**Camera on the Simulator:** the Simulator has no camera. The Camera screen detects
that and shows **Choose a Photo** instead, so the whole flow (pick → review → send)
still works on a laptop. On an iPhone it uses the real camera.

## Running the tests

Press **⌘U** (Product → Test). The tests live in `Axolotls/AxolotlsTests/`. Most use Swift Testing
(`import Testing`, `@Test`, `#expect`); the account tests use XCTest. They don't touch the
network: Firebase and the camera are replaced with fakes. The template UI tests are skipped.

We were able to reach at least 90% code coverage on all Models and ViewModels. This can be verified by running ⌘U, but evidence of this is below.

<img src="ViewModelCoverage.png" width="750">
<img src="ModelCoverage.png" width="750">



## Firebase

| | |
|---|---|
| Project | `afterglow-6099d` (the app's config is `Axolotls/Axolotls/GoogleService-Info.plist`) |
| Firestore | A **named** database, `afterglow`. Always use `Firestore.app` (in `FirestoreProvider.swift`), never `Firestore.firestore()`, which would read and write an empty default database. |
| Authentication | Email/password |
| Cloud Storage | Holds the photos. Storage needs the **Blaze** plan. Then go to **Build → Storage → Get started**, open **Rules**, paste `firebase/storage.rules`, and **Publish**. |

The Sprint 3 project (`axolotls-d0d4f`) with the 539 sample documents is only used by the playground below.

### Data the app reads and writes

Field names in Firestore are `snake_case`. Swift properties are `camelCase`, mapped with `CodingKeys`.

| Path | Model | Part |
|---|---|---|
| `users/{uid}` | `UserProfile` | A |
| `usernames/{username}` | `UsernameClaim` | A |
| `groups/{groupId}` (`name`, `description`, `mode`, `created_at`, `reveal_at`, `join_code`, `photo_count`, `active_game_session_id`) | `Group` | B (C adds 1 to `photo_count` per photo, D sets `active_game_session_id`) |
| `membership/{autoId}` (`user_id`, `group_id`, `role`, `membership_status`, `joined_at`, `last_opened`) | `Membership` | B |
| `friends/{autoId}` (`user_id1`, `user_id2`, `status`) | `Friend` | B |
| `groups/{groupId}/photos/{photoId}` (`photo_asset`, `group_id`, `photographer_id`, `captured_at`, `quest_id`, `quest_prompt`) | `GroupPhoto` | C |
| `groups/{groupId}/quests/{questId}` (`prompt`, `checkable`, `order`, `starts_at`, `ends_at`, `source`) | `Quest` | C (Gemini writes them when a group is created) |
| `groups/{groupId}/game_sessions/{sessionId}` (`host_id`, `participant_ids`, `ready_ids`, `game_status`, `rounds`, `started_at`, ...) | `GameSession` | D |
| `groups/{groupId}/game_sessions/{sessionId}/guesses/{round}_{userId}` | `PhotoGuess` | D |
| Storage `groups/{groupId}/photos/{photoId}.jpg` | the image | C |


A group's photos are revealed when `reveal_at` passes. That's also when the camera stops accepting new ones.
A group moves to the Archive 3 days after that.

## Code layout and team conventions

```
Axolotls/
├── Axolotls/                 app target
│   ├── AxolotlsApp.swift     configures Firebase, injects AppSession
│   ├── FirestoreProvider.swift   Firestore.app (the "afterglow" database)
│   ├── Models/               Codable structs, one per Firestore collection
│   ├── Theme/                AppTheme: shared colors and screen backgrounds
│   ├── ViewModels/           @Observable / ObservableObject state for screens
│   └── Views/                SwiftUI screens (Views/Camera/ and Views/Reveal/ hold the camera and the game)
├── Services/                 Firebase and device code (AccountService, the *Store types, PhotoService, CameraSession, ...)
├── AxolotlsTests/            unit tests (Swift Testing)
└── AxolotlsUITests/          UI tests (optional)
```

- **New files are picked up automatically.** These folders are synced folders in Xcode,
  so adding a `.swift` file doesn't change `project.pbxproj`. Each part can work in its own
  files without merge conflicts.
- **The project file is shared.** Adding a package or changing a build setting edits
  `project.pbxproj`. Tell the team when you do, and pull before you push. Part C added
  `FirebaseStorage` and the camera permission text (`NSCameraUsageDescription`).
- **Who's signed in:** read `@EnvironmentObject var session: AppSession`, then `session.userID`.
- **`Group` hides SwiftUI's `Group` view.** Write `SwiftUI.Group { ... }` when you mean the view.
- **Colors and backgrounds** come from `Theme/AppTheme.swift` (`AppTheme.coral`, `ScreenBackground()`, ...),
  so screens don't each define their own.
- **Firebase goes behind a protocol.** View models take a store or service protocol (`GroupsStore`,
  `AccountServicing`, `PhotoUploading`, ...), and the tests pass in a fake.
- **Branches:** one branch per feature or fix, merged into `main` with a pull request that a teammate merges.



### Firebase setup for the Gemini prompts

Gemini writes each new group's photo prompts. Without this setup the app still works: groups
get the built-in prompts instead.

1. In the [Firebase console](https://console.firebase.google.com/), open the project and go to
   **AI Services → AI Logic**. Click **Get started** and choose the **Gemini Developer API**.
   The workflow turns on the APIs it needs. No Gemini API key goes in the app.
2. That workflow also turns on **App Check** for AI Logic, so Gemini only answers apps that pass it.
   Debug builds use App Check's debug provider (set up in `AxolotlsApp.swift`):
   - Run the app once on your phone or Simulator.
   - Find `App Check debug token: '…'` in the Xcode console and copy the token.
   - In the Firebase console, go to **Security → App Check → Apps**, open the ⋮ menu next to the iOS app,
     and choose **Manage debug tokens**. Add the token there.
   - Each phone or Simulator needs its own token, and a new one after reinstalling the app.
   - Don't commit tokens to GitHub.
   - Release and TestFlight builds don't use the debug provider, so they get the built-in prompts
     until App Attest is set up for the app in App Check. Run the demo from a Debug build.
3. Xcode adds the `FirebaseAILogic` and `FirebaseAppCheck` packages the first time you open the
   project. They're already in `project.pbxproj`, and they come from the same Firebase package as the others.


---



### Keeping keys out of GitHub
After filling in `Secrets.swift`, run this once so git ignores your local edits:
```
git update-index --skip-worktree Sprint3API.playground/Sources/Secrets.swift
```

