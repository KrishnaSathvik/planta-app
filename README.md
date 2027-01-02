# Garden companion for iPhone

A gardening app that knows where you live. It says what to plant and when, what your garden needs today, what's wrong with a plant, and what to do if you miss a date. The name shown in the app is a stand-in and is set in one place, `Config/Name.xcconfig`.

Working on the code? Start with [AGENTS.md](AGENTS.md): what's done, what isn't, and how to build it.

No account and no server. Everything someone enters stays on their phone. The app asks the National Weather Service, NOAA and the Regional Climate Centers for weather, using a location rounded to about half a mile.

## What's here
| Folder | What it is |
|---|---|
| `Packages/GardenKit` | The thinking: planting dates, watering, growth, jobs, layout, problems, questions. Tested on its own. |
| `Garden` | The iPhone app |
| `GardenWidgets`, `GardenWatch` | Home and Lock Screen widgets, and the watch app |
| `Shared` | Colors, and what the phone tells the widgets and the watch |
| `Art` | Original photos with their licences |
| `docs` | Journeys, data format, and the planting dates used as checks |

## Building
Open `Garden.xcodeproj` in Xcode 26 or later and run the `Garden` scheme. The project file is written by `scripts/project.py`; run it again only if you add a target or a setting. Logic tests: `swift test` in `Packages/GardenKit`.

## Where the facts come from
Every plant and problem keeps its own sources in the data files, mostly state university extension services, and the app shows them. Frost dates are NOAA's 1991 to 2020 averages. In places that hardly freeze, the app uses dates published for that area instead: Florida, coastal and southern California, the low desert, south Texas, the Gulf coast and Hawaii. Places and plants with no published dates are told so.

See [CREDITS.md](CREDITS.md) for photos, lettering and data.
