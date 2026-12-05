# App Store Screenshots

This file specifies the screenshots in [`screenshots/`](../screenshots) and how to retake them.
App Store Connect shows them on the store listing, and App Review checks them.

## What they show

Seven screenshots per device and language, each a real signed-in screen of the app in a device frame under a two-line headline, with the screen's key part lifted out as a card.
[Guideline 2.3.3](https://developer.apple.com/app-store/review/guidelines/#2.3.3) asks screenshots to show the app in use, not mainly a title, login, or splash screen, so every one shows an actual screen with real content.
The first one leads with the brand and the claim, as it is the one most people see.
The last one is in dark mode, so the listing shows that the app supports it.

| File | Headline (en-US / de-DE) | Screen | Lifted out |
| --- | --- | --- | --- |
| `01-browse.png` | Browse the vibe. Find your type. | Discover feed | Three events |
| `02-dashboard.png` | Your next event and top picks for you / Dein nächstes Event und Top-Tipps für dich | Dashboard | "Your next event" card |
| `03-discover.png` | What’s on nearby all in one feed / Events in deiner Nähe alles in einem Feed | Discover feed | One event |
| `04-event-details.png` | Every detail at a glance when, where and what / Alles auf einen Blick wann, wo und was | A public event by @vibetype | Details block |
| `05-create-event.png` | Host your own event ready in minutes / Dein eigenes Event in wenigen Minuten | Create-event form, partly filled in | Description |
| `06-your-event.png` | Invite your guests and check them in / Lade deine Gäste ein und checke sie ein | The demo account's own event | Edit, Guests, and Check-in buttons |
| `07-poster-hunt.png` | Spotted a poster? Snap it and earn points / Plakat entdeckt? Knipsen und punkten | Poster hunting, dark mode | A pointer dragging a poster photo to "Choose from library" |

The iPad set shows the same screens without lifted cards, except for the pointer and photo on `07`.

## Required sizes

The [screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications) require at least one screenshot for iPhone with Dynamic Island (medium display), 1206 × 2622 or 1179 × 2556 pixels in portrait, and, if the app runs on iPad, for the 13-inch iPad, 2064 × 2752 or 2048 × 2732 pixels.
Other iPhone and iPad sizes are optional; when the interface is the same across sizes, App Store Connect scales the required sets for them.
Each size takes up to 10 PNG or JPEG files without an alpha channel.

| Folder | Display | Simulator | Pixels |
| --- | --- | --- | --- |
| `iphone-6.3` | iPhone with Dynamic Island (medium) | iPhone 17 Pro | 1206 × 2622 |
| `ipad-13` | 13-inch iPad | iPad Pro 13-inch (M5) | 2064 × 2752 |

Each folder exists once per store language: `screenshots/en-US/` and `screenshots/de-DE/`.
The header and search results artwork in `screenshots/header/` serves both languages; [header-artwork.md](header-artwork.md) specifies it.

## Privacy

The screenshots are public.
They may only show the App Review demo account, its own events, and public events whose organizers would not mind.
Its credentials are in App Store Connect under App Review Information; never commit them or type them into a shell.
Currently `02` and `06` show the demo account's public event "Board Game Night", `06` with the account's username, and `01`, `02`, `03`, and `04` show public events.

## Retaking them

The screenshots are framed from raw captures of these screens, signed in with the demo account, at the devices' point sizes and scale (393 × 852 at 3x and 1032 × 1376 at 2x): `/dashboard`, `/event` (discover), a public event page, `/event/create`, the demo account's own event, and poster hunting, in light mode and, for poster hunting, dark mode.
The German set uses the same paths with a `/de` prefix, such as `/de/event`, not a query parameter.
The steps below take them in the simulator; keep them out of `screenshots/`, which only holds the framed set.

1. Let the app open a URL at launch through a local-only change, and revert it afterwards. In `vibetype/Settings.swift`, replace the `rootUrl` line with:

   ```swift
   let rootUrl = URL(string: ProcessInfo.processInfo.environment["START_URL"] ?? "https://vibetype.app/?source=pwa")!
   ```

2. Build for the simulator:

   ```sh
   xcodebuild -project vibetype.xcodeproj -scheme vibetype -configuration Debug -sdk iphonesimulator -derivedDataPath build build
   ```

3. Create fresh simulators of the two devices above with `xcrun simctl create`. Fresh ones start in English. An existing simulator once set to German keeps sending German to the web app even after switching its language back.

4. On each booted simulator, set light appearance and a clean status bar, then install the app:

   ```sh
   xcrun simctl ui <udid> appearance light
   xcrun simctl status_bar <udid> override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100
   xcrun simctl install <udid> build/Build/Products/Debug-iphonesimulator/vibetype.app
   ```

   For poster hunting in dark mode, use `appearance dark`.
   Rebooting a simulator clears the status bar override, so set it again after a reboot.

5. Launch the app once, answer the privacy screen with "Only necessary", and sign in with the demo account. The web view keeps the session for later launches. Simulators appear in Xcode's Device Hub (`Xcode.app/Contents/Applications/DeviceHub.app`).

6. Open each screen and capture it, waiting until images have loaded:

   ```sh
   xcrun simctl terminate <udid> si.maev.twa
   SIMCTL_CHILD_START_URL='https://vibetype.app/dashboard' xcrun simctl launch <udid> si.maev.twa
   sleep 10
   xcrun simctl io <udid> screenshot --type=png captures/en-US/iphone/01-dashboard.png
   ```

   For the German set, use the `/de` URLs and append `-AppleLanguages "(de)" -AppleLocale de_DE` to `xcrun simctl launch`.

7. On the create-event form, fill in name, description, start and end, and "in person", but do not submit, or the account gets a duplicate event.

8. Look at every screenshot before keeping it: no spinner, empty list, error, toast, open keyboard, or red spell-check underline. Swiping down at the top of a page reloads it and empties forms.

9. Check the sizes, then revert the patch and clear the status bars:

   ```sh
   sips -g pixelWidth -g pixelHeight captures/*/*/*.png
   git checkout -- vibetype/Settings.swift
   xcrun simctl status_bar <udid> clear
   ```

Then frame them: headline in Raleway, the capture in a device frame with a 9:41 status bar, and the lifted part at 1.25 times its size on the screen, in its own place.
The layout script that made the current set is not in this repository yet.

## Storage

The PNGs are tracked with Git LFS through `.gitattributes`, so replacing them does not grow the Git history.
Install Git LFS before committing new ones.

## When to retake

Retake the affected screenshots when the web app's layout or wording on these screens changes visibly, when Apple changes the required display sizes, or when an event shown has passed long enough to look stale.
