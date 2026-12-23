# Personal OpenBubbles build

This branch modernizes the Material inbox and FaceTime call history while retaining the upstream database, registration, call and messaging services. The original `rustpush` branch remains unchanged.

## Local setup

```sh
git clone --branch personal-ui https://github.com/alyssadicarlo/openbubbles-app.git
cd openbubbles-app
git remote add upstream https://github.com/OpenBubbles/openbubbles-app.git
git submodule update --init --recursive
flutter doctor -v
flutter pub get
flutter run --flavor alpha
```

The Android Gradle file specifies Java 21, compile/target SDK 36 and min SDK 24. Install the Android SDK and appropriate Flutter/Rust toolchains. Submodules use SSH URLs; configure GitHub SSH authentication first if needed. The existing alpha flavor uses a different Android application ID from production, which allows side-by-side installation; do not assume hosted activation or notifications will work until tested. Select the Material skin in the app to see the UI changes. The exact SDK versions and build have not been validated on-device.

## Verify before using daily

- Inbox: search, all/unread/pinned filters, paging, swipe actions, long-press selection, archive, deleted conversations and compose.
- Navigation: Calls and Settings open the existing pages; back returns to Messages; check narrow phone and tablet layouts.
- Calls: place and receive calls; join an active group; missed calls and recent-call redial; switching between Wi-Fi and cellular.
- Camera regression (reported by owner): rear camera video is flipped for the recipient. Verify whether the issue is horizontally mirrored or rotated. Test with readable text in the frame, front/rear camera, switch in both directions, portrait/landscape, incoming/outgoing. Remote video must not be mirrored; front-camera mirroring may be appropriate for local preview only.

## Camera investigation

The checked-out `rustpush` baseline uses `FaceTimeActivity.kt` and `CachedWebview.kt` for the Android FaceTime media view; `rustpush_service.dart` launches it after signaling. `CachedWebview.kt` currently patches Apple's `main.js` and requests camera access, but does not own a camera transform. No speculative changes to the remote media pipeline have been made. Determine which installed release exhibits the issue and reproduce on an actual call before changing transforms; a newer native-media implementation may require investigation in a different path/submodule.

## Next steps

Build and test the baseline redesign, modernize the conversation detail/composer and incoming/in-call views, then resolve the camera bug on physical devices. Keep protocol and activation changes isolated from UI work.
