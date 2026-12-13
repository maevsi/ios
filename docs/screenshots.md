# App Store Screenshots

This file specifies the screenshots in [`screenshots/`](../screenshots) and how to retake them.
App Store Connect shows them on the store listing, and App Review checks them.

## What they show

Seven stylized screenshots per device and language, each a real signed-in screen of the web app in a device frame under a two-line headline, with the screen's key part lifted out as a card.
Dates show no year, so the screenshots don't look dated.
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
| `06-your-event.png` | Invite your guests and check them in / Lade deine Gäste ein und checke sie ein | The test account's own event | Edit, Guests, and Check-in buttons |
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
They may only show the store test account, its own events, and public events whose organizers would not mind.
The test account's display name is a placeholder, as `06` shows it; never take them with a personal account.
Never commit the test account's credentials or type them into a shell; the main developer hands them out.
Currently `02` and `06` show the test account's public event "Board Game Night", `06` with the account's display name, and `01`, `02`, `03`, and `04` show public events.

## Retaking them

The app shows the web app full screen, so the screenshots are framed from captures of the web app in a browser, signed in with the test account, at the devices' point sizes and scale (393 × 852 at 3x and 1032 × 1376 at 2x): `/dashboard`, `/discover`, a public event page, `/event/create`, the test account's own event, and poster hunting, in light mode and, for poster hunting, dark mode.
The German set uses the same paths with a `/de` prefix, such as `/de/discover`.

The scripts in [maevsi/design's `vibetype/app/store-screenshots/`](https://github.com/maevsi/design/tree/main/vibetype/app/store-screenshots) take the captures and frame them for both stores: headline in Raleway, the capture in a device frame with a 9:41 status bar, and on iPhone the lifted part at 1.25 times its size on the screen, in its own place.
Their [README](https://github.com/maevsi/design/blob/main/vibetype/app/store-screenshots/README.md) has the steps; copy the App Store sets from their output into `screenshots/`.

## Storage

The PNGs are tracked with Git LFS through `.gitattributes`, so replacing them does not grow the Git history.
Install Git LFS before committing new ones.

## When to retake

Retake the affected screenshots when the web app's layout or wording on these screens changes visibly, when Apple changes the required display sizes, or when an event shown has passed long enough to look stale.
