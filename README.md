# CineBox

CineBox is an open-source media app built with Kotlin Multiplatform and Compose Multiplatform. Bring your own sources to create a library with artwork, ratings, subtitles, and playback progress.

CineBox is based on [Nuvio Mobile](https://github.com/NuvioMedia/NuvioMobile). Nuvio service links, protocols, and attribution are retained where needed for compatibility.

## Downloads

- [CineBox GitHub releases](https://github.com/argamerzz9582-debug/CineBox/releases)
- The existing prerelease is a debug-signed test build. Debug builds use `com.cinebox.app.debug` and release builds use `com.cinebox.app`, so they install separately and do not automatically share data.
- No CineBox Play Store or iOS distribution is currently published here. The upstream Nuvio store feeds distribute Nuvio, not CineBox.

Android requires version 7.0 (API 24) or later.

## Accounts and Supabase

CineBox uses Supabase email/password signup, sign-in, session refresh, and sign-out. Builds default to the CineBox Supabase project's URL and public publishable key. Email confirmation is disabled for this project, so new accounts can sign in immediately. Email addresses are not verified; users can register addresses they do not own, which increases impersonation and account recovery risks. Configure appropriate abuse protection and rate limits before public use.

The project's Auth redirect still defaults to `http://localhost:3000`. Signup does not need this redirect, but email-based password recovery or email changes need a real landing page and a suitable SMTP provider before they can work reliably.

To use a different Supabase project for local builds, add these values to the ignored `local.properties` file in the repository root (create it if needed):

```properties
NUVIO_SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co
NUVIO_SUPABASE_ANON_KEY=YOUR_SUPABASE_PUBLISHABLE_OR_ANON_KEY
```

The same names can be provided as environment variables. These values are embedded in the app and are public client configuration; **never use a Supabase secret or service-role key**. Apply appropriate row-level security policies to any exposed database tables.

For GitHub Actions, `NUVIO_LOCAL_PROPERTIES_BASE64` can contain base64-encoded `local.properties` to override the default project or supply other runtime settings. Overrides take precedence over the CineBox defaults. Do not commit `local.properties` or private credentials to the repository.

The CineBox project has profile, add-on, and mobile settings sync schemas in [`backend/migrations`](backend/migrations), with row-level security restricting each user to their own data. Add-on URLs and settings can contain sensitive information and are stored on the server; do not treat the publishable key as an authorization secret.

This is **not** the complete Nuvio backend: library and watch-history synchronization, profile PINs, TV linking, watch parties, and account deletion still need additional secured database functions or services.

## Build from source

```bash
git clone https://github.com/argamerzz9582-debug/CineBox.git
cd CineBox
```

### Android

Install JDK 17 and the Android SDK, then run:

```bash
./gradlew :androidApp:assembleFullDebug -Pnuvio.android.distribution=full
```

The Gradle output is `androidApp/build/outputs/apk/full/debug/androidApp-full-debug.apk`. The GitHub Actions workflow publishes it as `CineBox.apk`. Debug builds are signed with a debug key and are for testing, not production distribution.

### iOS

iOS development requires macOS and Xcode:

```bash
env NUVIO_IOS_DISTRIBUTION=full xcodebuild \
  -project iosApp/iosApp.xcodeproj \
  -scheme iosApp \
  -configuration Debug \
  -sdk iphonesimulator \
  -derivedDataPath build/ios-derived-full-simulator \
  CODE_SIGNING_ALLOWED=NO \
  build
```

## License

[GNU General Public License v3.0](./LICENSE)
