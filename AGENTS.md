# Garden companion: notes for coding agents

An iPhone gardening app with widgets and a watch app. It says what to plant and when, whether to water, what's wrong with a sick plant, and what to do after a missed date. No account, no server, no keys. "My Garden" is a stand-in name.

Status below is as of January 2, 2027, at commit `ba860a7`. Update it in the same commit as the work it describes.

**Most important thing to know:** the last commit built and tested on a Mac is `43c3e55`. Everything after it has passed a syntax check and the logic tests, but Xcode has never compiled it. Expect a few compile errors first.

## Start here on a Mac

Needs Xcode 26 or later (iOS 26 and watchOS 26). There are no outside packages to fetch.

```bash
git clone https://github.com/KrishnaSathvik/planta-app.git
cd planta-app
open Garden.xcodeproj
```

Pick the `Garden` scheme and an iPhone simulator, then Run. The simulator needs no signing team.

From the command line (put in a simulator you have; `xcrun simctl list devices available` shows them):

```bash
# Build the app, widgets, watch app and the tap-through tests
xcodebuild build-for-testing -project Garden.xcodeproj -scheme Garden \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -derivedDataPath build CODE_SIGN_IDENTITY=-

# Tap through the first open (the newest screens)
xcodebuild test-without-building -project Garden.xcodeproj -scheme Garden \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -derivedDataPath build -only-testing:GardenUITests/FirstOpenTests

# Logic tests, no simulator needed
cd Packages/GardenKit && swift test
# The same, plus the real weather services
LIVE=1 swift test
```

Test classes: `FirstOpenTests` (setup), `WalkTests` (everyday use), `AccessTests` (VoiceOver names).

**On a real iPhone:** set your team for the Garden, GardenWidgets and GardenWatch targets. If Apple says an identifier is taken, change it everywhere it appears:
- `BASE` in `scripts/project.py`, which writes the project file
- the app group in `Config/Garden.entitlements` and `Shared/Glance.swift`
- the background task in `Config/Garden-Info.plist` and `Garden/Services/Reminders.swift`

`scripts/project.py` rewrites `Garden.xcodeproj`, so a team or setting changed only in Xcode is lost the next time it runs. Put lasting changes in the script too. New Swift files need nothing: Xcode picks up the folders.

### Open straight to a screen
Debug builds take launch arguments (Scheme > Run > Arguments). They are in `Garden/Debug/Launch.swift`.

| Arguments | What you get |
|---|---|
| `-test -clean` | First open, with nothing saved |
| `-test -clean -example` | The example garden, July 28, 2027 |
| `-test -clean -example -shot <name>` | One named screen, such as `start-1-welcome`, `home-today`, `honolulu-plan` |
| `-test -tall` | Saves a picture of every screen to the app's Documents/tall. Add `-dark`, `-big` (large text) or `-phone` (one screen high) |

### GitHub's build machines
`dev`, `devb`, `devc` and `devd` start a Mac when their own file in `.github/workflows` changes. They are slow and **paused by the owner**, so don't touch those files. `kit` (logic tests) and `parse` (syntax) run by themselves on ordinary code changes.

## Where things are

| Folder | What it is |
|---|---|
| `Packages/GardenKit` | All the thinking: dates, watering, jobs, layout, problems, answers. No screens. Facts are JSON in `Sources/GardenKit/Resources` |
| `Garden/App` | `AppModel` (state), `Store` (the saved file), `Route` (every screen and panel) |
| `Garden/Screens` | One file per tab, plus `Start` (setup), `PlantPage`, `Panels` (sheets), `Settings` |
| `Garden/Design` | Type, buttons, pages (`Look`), charts, bed drawing, pictures, wording |
| `Garden/Services` | Weather, town lookup, camera and text reading, reminders, watch link |
| `GardenWidgets`, `GardenWatch`, `Shared` | Widgets, watch, and what the phone tells them. Colors are in `Shared/Palette.swift` |
| `docs/journeys.md` | How a person moves through the app. Read it before changing a flow |
| `docs/data-format.md` | The shape of every fact, and the wording rules |
| `docs/app-store-page.md` | Draft App Store words and picture list |

Tabs: Today, Explore, Garden, Plan, Help.

## Done: built and tested on a simulator (up to `43c3e55`)

- Today, with one main job, other jobs, watering and plants; the week; frost
- Planting dates by town or ZIP, plant pages, steps, kinds, comparing two plants, gardens by cuisine
- Beds, pots and rooms, one plant's page, photos over time, journal, seed box, reading a seed packet
- Sick plants: pick what you see, get likely causes, what to do, what not to do, and a check again later
- Questions, answered only from the app's own facts, the weather and the person's garden
- Plans, shopping list, missed dates, what if, harvests, money, soil amounts, the year in review
- Trips with a care sheet to share, winter, reminders, several places, saving a copy of the data
- Widgets and the watch app, light and dark, large text, VoiceOver names
- 50 plants, 41 plant problems, frost data for 127 places

All everyday walks passed, and every screen was pictured. The pictures aren't in this repo.

## Written, never built on a Mac (after `43c3e55`)

- Welcome that says what the app does; setup asks what you have first, then what's already growing
- A houseplants-only path with no town and no frost anywhere, including widgets and the watch
- Plants already growing start as growing, not as jobs to plant
- Season tab is now Plan (Plan my garden and the shopping list first); Plant tab is now Explore
- Places with no dates say the real reason, with "Pick other plants" or start anyway
- The page with subscription prices is gone
- Eight more local planting calendars (two for Hawaii, plus Mississippi, Alabama, south Louisiana and three in Texas), and more crops for Florida, California, Arizona and south Texas

50 logic tests cover this on Linux, including Honolulu, Miami and houseplants without a town.

## Next, in this order

1. Build in Xcode and fix compile errors.
2. Run `FirstOpenTests`, then `WalkTests` and `AccessTests`. Fix what fails.
3. Walk the new setup by hand as five people: a new gardener, someone with plants in the ground, houseplants only, Honolulu, Miami.
4. Look at every new screen in light, dark and large text. In the picture list their names start with `start-`, `home-`, `have-`, `january-`, `honolulu-`, `miami-` and `volcano-`.
5. Retake all the pictures with `-test -tall`.
6. Run it on a real iPhone: camera, naming a plant from a photo, seed packets, notifications, location, widgets, watch.
7. Take the App Store pictures (1320 by 2868) listed in `docs/app-store-page.md`.

## Not done

**Known gaps**
- A saved copy of someone's data can't be loaded back in. Photos aren't in the copy. Deleting the app loses the garden.
- Photo checks of sick plants and open questions need a paid service. None is connected (`PhotoService` in `Garden/Services/Eyes.swift`), and the app says so.
- Naming a plant from a photo uses the iPhone's own Look Up, and has never been tried on a real phone.
- Planting dates are for the United States only. Still missing: most herbs, flowers and fruit in Hawaii; anywhere there above 3,500 feet; most herbs and flowers in California's desert; Corpus Christi. Alaska uses frost dates.
- Pet safety is unknown for 19 of the 50 plants, and the app says so.
- How serious a problem is, recovery times, and how long hardy plants keep growing after frost are our own judgment. An expert should check them.

**Not built from the full idea**
- iCloud or sync, accounts, shared gardens, community
- The public website
- Siri, Apple Calendar and Apple Reminders, voice notes, home sensors
- Your own custom tasks and reminders
- Trees, shrubs, orchards, lawns, greenhouses, hydroponics
- Receipts, budgets, tool and fertilizer lists
- Achievements and goals
- PDF and spreadsheet exports
- Metric units and other languages
- Payments of any kind

## Rules for any change

**Facts**
- Never make up a plant fact, date or dose. Each one needs a page you opened and read, kept in its `sources`. No source means `null`, and the screen says it isn't known.
- No chemical product names or doses. Sick plant help is a best guess, never a diagnosis.
- Every photo needs a licence that allows use in an app, and a line in `CREDITS.md`.

**Words**
- Plain words a first-time gardener knows. No jargon and no technical terms on any screen.
- Never explain how the app works inside. Say what to do and why.
- American spelling and units. No dashes as punctuation, no exclamation marks.

**Look**
- Clean white and true black pages. Green is growing and the main button, blue is water and cold, orange is heat, ripe food and things to look at. Use `Ink`, never a new color.
- Living plants up front. No words on top of photos.
- A different chart for each question, with the answer as its title. No decoration.
- One clear next step per screen, always a way back, nothing more than three taps deep.
- Check light, dark and large text every time.

**Code**
- Rules and dates go in `GardenKit` with a test. Screens only show them.
- Change the garden only through `AppModel.change`. Changing it while it's being read made the app close.
- Everything stays on the phone. The only outside calls are Apple's location lookup and the US weather services.

## Waiting on the owner

- The real name (set in `Config/Name.xcconfig`)
- An Apple Developer account and signing team
- The price, and whether to pay for a photo and question service
- A support page and a privacy page with a real contact
- Someone who knows plant disease to check the advice
