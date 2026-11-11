# Launch checklist

Where Orbit Eats stands for a Google Play release, and what's left. The design
doc's Store Launch Checklist plus the technical steps it implies.

## Done in the project

- [x] Studio name "Basement Games" on the splash screen, Settings and credits (`balance/global.json` → `boot.studio_name`).
- [x] Version 0.11.0 (`project.godot` → `application/config/version`; Android `version/name` 0.11.0, `version/code` 11). Bump both for every store upload; `version/code` must always go up.
- [x] App icon rendered in Blender from the captain (`assets/icon/`): 1024 px master, 512 px project/Play icon, 192 px launcher icon and Android adaptive icon layers (wired into the Android export preset). Regenerate with `tools/make_icons.gd` (see BUILDING.md).
- [x] Debug menu only in debug builds (`OS.is_debug_build()`), so release exports hide it. The public play page is a debug export on purpose, for testing.
- [x] Privacy policy page: `store/privacy.html`, published with the web build at https://a-k983.github.io/orbit-eats-play/privacy.html and linked from Settings → Privacy.
- [x] Credits & licenses screen (Settings → Credits & licenses) with Godot's MIT license and its third-party notices.
- [x] Store listing text, feature graphic and five 1080 × 1920 screenshots in `store/`.
- [x] Remove Forced Ads, Restore Purchases, consent screen and privacy toggles.
- [x] Daily Quests, the 7-day login track (daily popup at launch) and the daily Mystery Crate.

## Needs you before a store release

1. **Contact email**: replace the placeholder in `store/privacy.html` (search for "CONTACT EMAIL"), then republish with `python tools/publish_web.py`.
2. **DejaVu font license file**: copy the license text from https://dejavu-fonts.github.io/License.html into `assets/fonts/LICENSE-DejaVu.txt`. The Credits screen shows that file automatically once it exists (until then it shows the link). The font's license requires its notice to ship with the game.
3. **Google Play developer account** (one-time US$25) at https://play.google.com/console.
4. **Release signing key**: create a private upload keystore (not committed to git) and set it in Godot's Android export preset or editor settings. Keep a backup; losing it means you can't update the app (Play App Signing reduces that risk).
5. **App Bundle build**: Play requires an `.aab`. In Godot: Project → Install Android Build Template, then enable *Use Gradle Build* and *Export Format: AAB* in the Android preset. The first Gradle build downloads its dependencies.
6. **AdMob**: create an AdMob account and app, then send me the App ID and the rewarded/interstitial ad unit IDs. Installing the Godot AdMob plugin also needs the Gradle build from step 5. `AdsManager` swaps `MockAdBackend` for the real backend.
7. **Play Billing**: create the four products in Play Console with the same IDs as `balance/global.json` → `iap.products` (`remove_ads`, `starter_bundle`, `retro_pack`, `galaxy_pack`), then install the Godot Google Play Billing plugin; `IAPManager` swaps `MockStoreBackend` for it. Review the placeholder prices.
8. **Store listing**: paste `store/STORE_LISTING.md`, upload the graphics, fill in the content rating questionnaire and data safety form.
9. **Testing tracks**: upload to Internal testing first, then a small closed test. New personal developer accounts must run a closed test with a minimum number of testers for 14 days before production. Check the current Play Console requirement.
10. **Soft launch**: per the design doc, release in one small market first and check day-1 retention (the Analytics log) before going global.

## Later

- iOS: needs a Mac (Xcode), an Apple Developer account (US$99/year), StoreKit and the iOS AdMob setup, plus App Store screenshots at Apple's sizes.
- Not built yet from the design doc: local notifications ("Your diner is full of cash!", "Your daily reward is ready"), language selection, and cloud save.
- Known gap: the web build takes about 10 s to load a planet behind the travel screen.
