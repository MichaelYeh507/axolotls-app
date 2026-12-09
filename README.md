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

Parts: **A** accounts and onboarding (Anabella), **B** groups, invites and friends (Stephanie),
**C** camera, photos and prompts (Michael), **D** reveal, guessing game and archive (Lily).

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

## Sprint 3 playground (archived)

`Sprint3API.playground` is the Sprint 3 API and JSON demo. It isn't part of the app: it has its own
Firebase project (`axolotls-d0d4f`), sample data (`Resources/seed.json`, made by `tools/make_seed.py`),
and screenshots in `docs/`. The steps below are only for running that demo.

### One-time setup (about 15 minutes)

Our project, `axolotls-d0d4f`, already has steps 1 and 2 done: Firestore (nam5, US) with
the demo rules published, and Anonymous sign-in on. Storage (step 3) is off. To run the
demo, do step 4 (paste the two keys) and step 5. The steps are here for anyone setting up
their own project.

#### 1. Create the Firebase project
1. Go to [console.firebase.google.com](https://console.firebase.google.com) → **Create a project**.
2. Name it (for example `axolotls`). Google Analytics can stay off.

#### 2. Turn on Firestore and Authentication
1. **Build → Firestore Database → Create database.** Pick a US location and start in **production mode**.
2. Open the **Rules** tab, replace everything with `firebase/firestore.rules`, and click **Publish**.
3. **Build → Authentication → Get started → Sign-in method → Anonymous → Enable → Save.**
   The playground signs in anonymously so the rules know a signed-in user is asking.

#### 3. Storage for photos (optional for the demo, needed for the app)
Cloud Storage now requires the **Blaze** (pay-as-you-go) plan, even though our usage
stays inside the free allowance.
1. Click **Upgrade** → Blaze and attach a billing account. Set a budget alert (for example $1) when asked.
2. **Build → Storage → Get started.** Choose a US region (`us-central1`, `us-east1` or `us-west1` keep the no-cost tier).
3. Open **Rules**, paste `firebase/storage.rules`, and **Publish**.

To skip Storage for now, set `storageBucket: ""` in step 4. Page 3 will then skip the upload.

#### 4. Fill in `Sources/Secrets.swift`
| Value | Where to find it |
|---|---|
| `projectID` | Firebase console → ⚙️ Project settings → General → **Project ID** (already filled in: `axolotls-d0d4f`) |
| `webAPIKey` | Same page → **Your apps** → the web app (ours is "Sprint3 playground") → SDK setup and configuration → `apiKey`. No app yet? Click **Add app** → Web (`</>`), register it without Hosting, and the key appears in its config. |
| `storageBucket` | `""` skips uploads. With Storage on, the Storage page header shows `gs://<something>.firebasestorage.app`; use the part after `gs://` |
| `geminiAPIKey` | [aistudio.google.com](https://aistudio.google.com) → **Get API key** → Create API key. No billing needed. |

#### 5. Run it
Use Xcode 26.0 or later, not a beta: the 26 betas had a bug compiling playgrounds that have a `Sources` folder.

1. Double-click `Sprint3API.playground` to open it in Xcode. It's set to run only when you press Run, so typing your keys won't fire any API calls.
2. Show the navigator (⌘1). The five pages are listed under the playground; `Sources` and `Resources` are below them.
3. Open a page and press **Run** (▶︎ at the bottom of the editor, or ⇧⌘↩). Output appears in the debug area (⇧⌘Y).

Run the pages in order:

| Page | What it does | What you'll see |
|---|---|---|
| **1 Seed Firestore** | Checks all 539 sample documents against the structs, then writes them | Each collection with its struct (`users → 28 × UserProfile`, ...), then "Firestore saved 539 documents" |
| **2 Read Firestore** | Reads the data back as Anabella (the user on the Figma screens) | Raw Firestore JSON → `GroupRecord` → the "Data accessed" struct for 18 panels: `HomeData`, `GroupOverview`, `CameraContext`, `QuestNotification`, `ArchiveData`, `GameLeaderboard`, `FriendDiscoveryData`, ... |
| **3 Gemini Quest Check** | Sends `quest-photo.jpg` and the current quest to Gemini, saves the verdict on a new photo | `CameraContext` → raw Gemini JSON → `QuestVerdict` → Storage upload → `GroupPhoto` |
| **4 Gemini Quest Ideas** | Has Gemini write quests for a new travel group, then creates the group | Gemini's JSON → `QuestIdeas` → `GroupRecord`, the creator's membership, invite code and quests saved |
| **5 Reset Demo Data** | Deletes everything pages 1–4 wrote (sample data, page 3's photo, page 4's group) | "Deleted N documents". Run it before recording so the data arrives on camera |



### Keeping keys out of GitHub
After filling in `Secrets.swift`, run this once so git ignores your local edits:
```
git update-index --skip-worktree Sprint3API.playground/Sources/Secrets.swift
```

