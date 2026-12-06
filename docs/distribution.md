# Mac distribution

## Current readiness

The fork builds a native arm64 app using Swift, AppKit/SwiftUI, CoreML/FluidAudio, Apple Foundation Models and system SQLite. The user has an Apple Developer account. The local Keychain currently exposes an Apple Development identity for team `29MKAR8G73`. A Developer ID Application identity was not available during this implementation session. Public notarisation has therefore not been attempted.

The fork uses bundle ID `com.jonrobbins.outloudlite`, display name Outloud Lite and a separate history directory. The proposed public repository is [jon-robbins/outloud-lite](https://github.com/jon-robbins/outloud-lite). Version 0.1.0, build 1, identifies the first fork build. Name and icon suitability should be checked before sale.

## Initial distribution route

Prepare a Developer ID–signed, notarised download. The Mac App Store requires sandboxing, while Apple's sandbox documentation restricts Accessibility-based control of other apps. This app's global modifier shortcut, context reading and automatic insertion require an App Store feasibility investigation before that channel can be promised. A change to the essential workflow is an owner product decision. [App Sandbox](https://developer.apple.com/documentation/security/protecting-user-data-with-app-sandbox), [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)

The first fork build has manual updates and removes upstream Sparkle configuration. A future automatic update channel needs its own signing key and release feed.

## Build-only preparation

From `apps/macos`, run `./scripts/release --build-only`. It creates a new timestamped directory under `.build/`, builds Release without signing, packages one app and writes its SHA-256 checksum. Existing release directories are retained. The archive is labelled unsigned and is intended for development verification.

## Signed public artifact

The account holder must make a Developer ID Application identity available and prepare a notarytool Keychain profile. Keep private keys and credentials in Keychain or the approved signing secret store. Configure these environment variables with the certificate's public name and the Keychain profile's name.

```sh
export OUTLOUD_SIGN_IDENTITY='Developer ID Application: <your certificate name>'
export OUTLOUD_NOTARY_PROFILE='<your keychain profile>'
./scripts/release --notarize
```

The script signs embedded Mach-O code before the outer bundle, enables hardened runtime, includes the microphone entitlement and secure timestamps, verifies the signature, submits the ZIP to Apple's notarisation service, checks for Accepted status, staples and validates the ticket, runs Gatekeeper assessment and packages the final app with a checksum. The notarisation wait has a 20-minute deadline. A non-Accepted result blocks release. Fetch the request's notarytool log and resolve the reported issue before retrying. [Notarisation workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)

Public upload and price activation require the owner's approval of the concrete verified release. Signing, notarisation and public upload are separate operations.

## Remaining release checks

- Validate the notarised, quarantined download on a clean account or second Mac, including first launch and permission prompts.
- Test real microphone input, hold/release, focus changes, safe paste, clipboard retention and secure-field exclusion.
- Test macOS 26 at runtime before publishing it as the minimum supported version. Build availability checks currently support compiling for 26.
- Verify transcription and cleanup with outbound network access blocked after setup. Account separately for shared Apple model processes when reporting memory.
- Finish the privacy-manifest/required-reason API audit against the final dependency lockfile and target SDK.
- Confirm app naming, distinct icon, support contact, privacy-policy URL, licence notices and any screenshots for the chosen channel.

## Optional commercial release

The owner's stated goal is a minimal, privacy-first app, with a possible USD 0.99 upfront price. The proposal is an upfront purchase. A direct-download paid channel needs a hosted checkout/download fee comparison before selecting a service. An eventual paid App Store release needs the Account Holder's Paid Apps Agreement, tax and banking setup, app record, privacy answers, screenshots and review notes after the sandbox feasibility check. Regional prices are configured in App Store Connect. [Paid agreement](https://developer.apple.com/help/app-store-connect/manage-agreements/sign-and-update-agreements/), [pricing](https://developer.apple.com/help/app-store-connect/manage-app-pricing/set-a-price)

Advertising remains a future product decision. Reassess network access, third-party SDK size, privacy disclosures and any tracking consent requirements before adding it. The initial implementation contains local dictation functionality and does not implement a commercial payment or ad system.
