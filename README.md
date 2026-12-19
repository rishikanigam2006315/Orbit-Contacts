# Orbit · Offline contacts for Android

Browse a directory, search by name or email, and maintain contacts without a connection. The Android app talks to DummyJSON. No API key or configuration is required.

[Watch the 80-second GIF](Orbit-Demo.gif) · Captured from Flutter widget frames with a real temporary Hive box, sample data and simulated connectivity and server acknowledgements. The GIF is a stepped walkthrough. Production uses the HTTP adapter and device connectivity stream.

## Screens & features

| Light | Dark | Sync center |
| --- | --- | --- |
| ![Light directory](docs/light.png) | ![Dark directory](docs/dark.png) | ![Sync center](docs/sync.png) |

- Light, dark and system appearance with a persisted selection in a dedicated Hive preferences box.
- Local sorting by name (A–Z / Z–A) and city, with unknown cities last.
- Clearable search, a connectivity summary, and status chips. The Sync Center exposes all pending actions, including deleted contacts, failure counts, and manual retry.
- Custom launcher icon and small-screen / large-text widget check.

## Run and verify

Use Flutter **3.29.3 stable** (Dart 3.7.2), JDK 17, Android SDK 35 and NDK 27.0.12077973. Connect an Android device or start an emulator.

```sh
flutter pub get
flutter run
```

Run all tests from the root with **flutter test --coverage**. The eleven tests exercise a temporary on-disk database, a fake remote, HTTP MockClient and the real editor widget. Measured LCOV line coverage was 104/111 data lines (94%) and 61/61 domain lines (100%). This excludes presentation and Android integration.

```sh
flutter analyze
flutter build apk --debug
```

APK output is at `build/app/outputs/flutter-apk/app-debug.apk`. The GitHub Actions workflow runs analysis, tests and a debug build, then uploads an artifact. A signed arm64 debug APK was packaged locally using the Flutter debug bundle and Android SDK tools. Its signature and archive were verified; the standard Gradle build and device runtime have not been verified locally.

## Design

```mermaid
flowchart TD
  UI[Flutter screens and GoRouter] --> B[Book Cubit]
  B --> R[DirectoryRepository interface]
  R --> S[Store]
  S --> H[Hive contact and queued action]
  S --> A[DummyJSON HTTP adapter]
  H -->|change notifications| B
```

- The composition root constructs the HTTP client, connectivity feed and Hive store. Constructor injection and BlocProvider let tests replace dependencies. Cubit keeps asynchronous pagination and query state outside the widgets without a separate event type per button.
- Immutable Contact and Entry values carry profile data and sync metadata. Hive fits this small directory because a single keyed write can persist a contact and its outstanding action together. No separate queue table can drift out of sync.
- Pages contain up to 20 users. Scrolling requests another page, and pull-to-refresh restarts at offset zero while retaining cached rows. Search waits 350 ms. A generation counter prevents old requests from changing current pagination, loading or error state. Late pages may warm the cache. Every visible result is filtered from Hive using the current name/email query.
- Only the directory fields are retained. Details show name, email, phone, city, employer and role. Initials cover missing and unreachable images. New entries require a name, email and phone.

## Ordering and recovery

Each row carries at most one outstanding action. A local edit overwrites the pending payload. Deleting an unsent creation cancels it. For an existing remote user, edit then delete leaves a single pending DELETE and immediately hides the row. A successful delete keeps a tombstone so a later GET cannot resurrect it. A worker compares the current entry with its request snapshot before acknowledging it. An edit made during a request therefore remains pending.

The worker runs on startup, writes and reconnection. Failed rows retain their attempt count and next eligible timestamp across restarts. Backoff doubles from 2 seconds to a cap of 256 seconds. Other rows can proceed. Retry sync bypasses the delay. The list counts failures including hidden deletes. Connectivity indicates an interface, so an unreachable service can still produce a retryable error.

DummyJSON simulates mutations. Orbit retains acknowledged local overrides, including tombstones. It uses independent local IDs because simulated POST IDs can repeat. A subsequent edit of a locally created profile sends its latest snapshot as a new POST. Removing such a profile only removes local state since the server never stored it. A persistent backend would need idempotency keys, real ID mapping and version reconciliation.

## Scope and checks

Try an empty offline launch, add and edit a contact, then reconnect. One pending row should become synced. Open a server contact, delete it offline and refresh after reconnecting. It should remain absent. Search while offline only covers previously cached pages. If a page fails, retry resumes that offset.

Sync runs while the app is active or on next launch. There is no background service, encrypted database, account integration or cross-device reconciliation. Filtering and sorting scan the local cache, suitable for this sample size. Photos are optional and may fall back to initials offline. The demo uses fixtures, so live service availability and Android-specific plugin behavior require a device check.
