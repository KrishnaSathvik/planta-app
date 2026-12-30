# Data format

Everything the app says about plants, dates and problems lives in JSON in `Packages/GardenKit/Sources/GardenKit/Resources/`.
Every fact comes from a page someone opened and read. Each record keeps its sources. No source, no fact: leave the field `null`.

Words: plain, short, kind. Write for someone who has never grown anything. No jargon (`transplant` → `plant out`, `germinate` → `sprout`,
`bolt` → `shoot up and turn bitter`, `determinate` → `stays short`, `deadhead` → `snip off old flowers`). Sentence case. No dashes as punctuation, no exclamation marks.
American units and spelling. Never copy sentences from a source.

## plants-*.json: array of
```json
{
 "id": "tomato", "name": "Tomato", "scientific": "Solanum lycopersicum",
 "kind": "vegetable",                       // vegetable, herb, fruit, flower, indoor
 "otherNames": ["Love apple"],              // names people may search for, including other languages used in the US
 "blurb": "One plain sentence on what it's like to grow.",
 "life": "annual",                          // annual, perennial, biennial (as home gardeners grow it)
 "difficulty": 2, "difficultyWhy": "Needs steady water and a stake.",   // 1 easy, 2 some care, 3 fussy
 "sun": { "least": 6, "best": 8, "note": null },        // hours of direct sun a day. Indoor plants: use "light"
 "light": null,                             // indoor only: { "level": "low|medium|bright", "note": "..." }
 "water": { "inchesLow": 1.0, "inchesHigh": 2.0, "note": "..." },       // inches a week, outdoor plants in the ground
 "indoorWater": null,                       // indoor only: { "whenDryInches": 1, "summerDays": [7,10], "winterDays": [14,21], "note": "..." }
 "spacing": 24, "rowSpacing": 36, "spread": 30, "height": 60,   // inches
 "seedDepth": 0.25,                         // inches, null if never grown from seed at home
 "pot": { "ok": true, "gallons": 5 },       // smallest pot that works
 "ways": ["plant", "seedIndoors"],          // plant (buy a small plant, slip, set, bulb or seed potato), seedIndoors, seedOutdoors. Easiest for a beginner first
 "plantWord": "small plant",                // what you buy for "plant": small plant, sets, cloves, seed potatoes, slips, bare-root plant
 "frost": {
   "type": "tender",                        // hardy (takes a hard frost), halfHardy (takes a light frost), tender (killed by frost), veryTender (also hates cold soil)
   "out": [7, 21],                          // days from the average last spring frost to put small plants outside, earliest and latest good day. Negative is before. null if not done
   "sow": null,                             // same, for seeds sown straight outside
   "indoorsWeeks": [6, 8],                  // weeks to grow seedlings inside before they go out, null if not done
   "soilF": 60,                             // coldest soil it should go into
   "survivesF": 32                          // coldest air a grown plant usually takes
 },
 "fall": { "ok": false, "lastDaysBeforeFrost": null },  // can it be planted again in late summer for fall? days before the average first fall frost that the last sowing should happen, if a source gives it
 "autumnPlanted": null,                     // garlic and the like: { "daysBeforeFirstFrost": [-14, 21] } counted from first frost; negative is after
 "heatF": null,                             // daytime highs above this for days make it fail or turn bitter (cool crops) or drop flowers (tomato, pepper, beans)
 "days": [60, 80], "daysFrom": "plant",     // to first picking; from "seed" or "plant" (small plant going outside)
 "sproutDays": [5, 10],
 "pickWeeks": 8,                            // how long picking usually goes on; 1 for a single harvest
 "yield": { "pounds": 10, "per": "plant" }, // usual home garden amount. per: plant or footOfRow. null if no source
 "pricePerPound": null,                     // leave null
 "how": [ { "do": "Pick a sunny spot", "say": "One or two short sentences." } ],      // 4 to 6 steps, from planting to established
 "care": [ { "id": "stake", "title": "Tie them to a stake", "why": "...", "fromDay": 14, "every": 10, "until": null } ],  // fromDay counts from going outside (or sowing). every and until may be null. Feeding, thinning, support, pruning, hilling
 "ready": { "signs": ["Full color", "Gives a little when squeezed"], "how": "Twist gently ...", "keep": "Counter, not the fridge, up to a week." },
 "mistakes": ["..."],                       // 2 or 3
 "goodWith": [ { "id": "basil", "why": "..." } ], "keepApart": [ { "id": "...", "why": "..." } ],  // only where a university source backs it. [] is fine
 "pets": { "dogs": "toxic", "cats": "toxic", "note": "Leaves and stems. Ripe fruit is fine." },    // toxic, safe or unknown. ASPCA only
 "people": null,                            // safety note for people, e.g. green potatoes, sap that stings
 "zones": null,                             // perennials: [3, 9] where it lives through winter outside
 "goodFor": ["beginner","pot","fast","shade","bees","lowCare","native","cutFlowers"],     // only what is true
 "varieties": [ { "name": "Early Girl", "days": 57, "say": "Ripens early, good for short summers." } ],     // 2 to 4 real ones, include a fast one where that matters
 "sources": [ { "title": "University of Missouri Extension G6461", "url": "https://...", "for": "spacing, water, days" } ]
}
```

## climate.json: array of
```json
{ "id": "USW00003963", "name": "Jefferson City", "state": "MO", "lat": 38.5911, "lon": -92.1558, "elevationFt": 573,
  "lastFrost": { "early": "03-27", "usual": "04-10", "late": "04-24" },
  "firstFrost": { "early": "10-12", "usual": "10-26", "late": "11-08" },
  "high": [12 numbers], "low": [12 numbers], "rain": [12 numbers] }
```
From NOAA's 1991 to 2020 normals. `usual` is the middle date (50 of 100 years). For the last spring frost `early` is the date with a 90% chance of a later frost and `late` the one with a 10% chance.
For the first fall frost `early` is the date by which 10% of years have had frost and `late` 90%. All three are `null` where it almost never freezes.

## calendars.json: array of
For places where counting from frost dates goes wrong (Florida, the low desert, coastal and valley California), published planting calendars are used instead.
```json
{ "id": "fl-central", "name": "Central Florida", "source": { "title": "...", "url": "..." },
  "crops": { "tomato": [ { "way": "plant", "from": "02-01", "to": "03-31" } ] } }
```

## problems.json: array of
```json
{ "id": "septoria", "name": "Leaf spot", "proper": "Septoria leaf spot", "kind": "disease",       // disease, pest, care, weather
  "plants": ["tomato"],                     // plant ids, or ["any"], ["indoor"]
  "signs": ["spots"],                       // see list below
  "where": ["lowLeaves"],                   // lowLeaves, newLeaves, allLeaves, stem, flower, fruit, wholePlant, underLeaves, soil
  "looks": "Small round spots with dark edges and pale middles.",
  "tellApart": "Early blight makes bigger brown patches with rings.",
  "favors": ["wet"],                        // wet, dry, hot, cold, humid, shade, newlyPlanted, overwatered, underwatered, crowded, pot
  "serious": 2,                             // 1 it will be fine, 2 act this week, 3 act today
  "spreads": true,
  "doNow": ["..."], "dont": ["..."],        // 2 to 4 each, cautious, no chemical product names or doses
  "watch": "What better looks like, and by when.", "checkAgainDays": 7,
  "getHelp": "When to show it to a local expert.", "sources": [ ... ] }
```
`signs`: spots, yellow, brown, wilting, curling, holes, sticky, webs, powder, pale, dropping, slow, noFlowers, noFruit, fruitSpots, fruitSplit, leggy, bugs, rot, purple
