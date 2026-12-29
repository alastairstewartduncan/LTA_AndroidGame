# LTA: Longridge Theft Auto

An open-world driving and shooting game for Android, set in Longridge, Lancashire. Built in Godot 4.6.

![Longridge from above Berry Lane](docs/town.jpg)
![Market Place](docs/market-place.jpg)
![Fell Brow](docs/fell-brow.jpg)
![Berry Lane](docs/berry-lane.jpg)
![Hold-up](docs/hold-up.jpg)
![Police helicopter](docs/helicopter.jpg)
![Grass](docs/grass.jpg)
![Night](docs/night.jpg)
![The Tunnel](docs/tunnel.jpg)
![Map](docs/map.jpg)

![Berry Lane, busy](docs/berry-lane-busy.jpg)
![Articulated lorry](docs/artic.jpg)
![Beer tent](docs/beer-tent.jpg)

![Grimsargh, St Michael's](docs/grimsargh.jpg)
![Mayhem Lodge](docs/party.jpg)

## New in 1.5: Grimsargh, and updates by themselves
- Grimsargh at its true place, joined to Longridge by the real Preston Road (B6243): 58 named streets, 20 km of road, the village green, St Michael's church, the village hall, The Plough, the Wetlands and Alston Lane, on measured ground heights
- Mayhem Lodge on Carbis Avenue, an invented party house you can walk into: lit dance floor, decks, bar, pool, and a back room with every gun
- Start in Longridge, on Grimsargh green or at the party. Taxis between them. New jobs: Gatecrashers, Beer Run
- The game checks this repo as it opens. Updates carry only the files that changed, are checked by SHA-256, and are undone if they will not start
- Squares of country load as you drive. Tools: `g1_map.py`, `g2_streets.py`, `g3_net.py`, `g4_build.py`, `g_marks.py`

### Publishing an update
`GODOT=godot python3 tools/publish.py CODE NAME BASECODE=dist/base/BASECODE.pck`, then push. Phones read `update/latest.json` on `main`. Keep the `.pck` made with each full app (`--export-pack Android dist/base/CODE.pck`). A new engine version, or a new setting in `project.godot`, needs a new full app.

## New in 1.4: the graphics overhaul
- Walls, roofs, roads, grass and hedges from scanned surfaces, graded to Longridge: coursed local sandstone, cottage rubble with thick lime joints, Welsh slate, plain stone lintels and castle chimney pots, after Ribble Valley Council's conservation area appraisal
- Sky light baked for every 200 m square, so alleys, eaves and the ground under trees are properly shaded, day and night
- Grown oak, sycamore, beech, birch, fir and pine; verge grasses, bracken, nettles, dandelions
- Photographed skies, mirrored in paint and glass; puddles with raindrops; morning mist
- Windows set back in stone surrounds, gutters, downpipes, ridge tiles; planters, baskets, cafe tables and A-boards by the shops
- Tools: `2c_scans.py`, `c_light.py` + `lightbake.c`, `6b_veg.py`, `6c_tufts.py`, `veg.py` + `cardrast.c`, `sky.py`; bake plants with `veg.gd`

Surface scans, plants and skies: [Poly Haven](https://polyhaven.com) and [ambientCG](https://ambientcg.com), both CC0, fetched from the `zuujis-cc0` copies on GitHub.

## New in 1.3
- People and cars rebuilt: 16 MakeHuman characters, cars with real lamps, plates, cabins, reflections and dents
- New handling: tyre grip, front/rear/four-wheel drive, gear changes, body roll. Every car is quicker, with a NOS button
- Three extreme cars: Pendle W16, Bleasdale LM24, Jeffrey Hill E2 (roughly 255 to 300 mph flat out)
- 12 guns and explosives. A free gun crate on Berry Lane and at the holiday park
- About twice the traffic and people, with box lorries, artics, caravans, campervans and motorhomes. A setting for quiet, busy or packed
- Ridge Top, an invented holiday park off Higher Road: caravans to tow away, tents, campers and a walk-in beer tent
- Hitchhikers, and a wall at the edge of the map so fast cars cannot leave it

## Install
The APKs in `dist/` are version 1.2.0. Later versions are over GitHub's 100 MB file limit, so they are not stored here: run `build_apk.sh` to make it.

If `LTA.apk` crashes on your phone, install `dist/LTA-OpenGL.apk` over it: same game and save, different graphics path.

Copy `dist/LTA.apk` to the phone, open it and allow installs from that source. Android 7 or later, 64-bit ARM.

## What's in it
- 40 km of real, named Longridge streets, traced from OpenStreetMap, with the real hills, reservoirs, churches and mills
- Houses, shops, mills and schools stand on their real Ordnance Survey footprints, with roof lines, hedges, field walls and trees placed from the Environment Agency laser survey. Ground heights are measured, so Berry Lane, Fell Brow and Calfcote Lane climb as they really do
- 26 vehicles to drive or tow, traffic that keeps left, police with five wanted levels
- The Tunnel: a 48-bay garage with resprays, wheels, upgrades and a showroom. Doors at Station Yard and Shay Lane
- 8 story missions, pie deliveries for Andertons, gun shop, respray, clothes and food
- Two playable characters, Danny and Shaz, swapped from the phone
- Phone jobs: taxi fares, street races against three rivals, a car export list, a mechanic who brings your cars, and local gossip that reacts to you
- Shop hold-ups, police roadblocks at three stars and a helicopter at four, which can be shot down
- Ragdolls, climbing over walls, bailing out of moving cars, a slow-motion weapon wheel, and bins and cones you can send flying
- Rooms behind the windows, wind-blown grass, and 3D resolution that adjusts itself to hold the frame rate
- Day and night, rain, three radio stations, sat-nav routing, autosave

## Layout
| Path | What |
|---|---|
| `game/` | Godot project (`scripts/`, `shaders/`, baked assets in `data/`) |
| `tools/` | Python generators for roads, textures, world, people, cars, trees and sound |
| `game/tools/` | Godot bake scripts and the automated playtest |
| `build_apk.sh` | Rebuilds the APK |
| `signing/` | Debug signing key. Make a private key before any store release |

The Python tools read map captures, the MakeHuman base mesh and CMU motion files from a scratch folder that is not in this repo (`/home/claude/dl` in the scripts). The baked results are all in `game/data`, so the game builds without them.

Playtest: `godot --path game -- --test all` (or `new`, `race`, `walk`, `fight`, `garage`, `night`, `traffic`, `story`, `touch`, `map`).

## Credits
- Street layout © OpenStreetMap contributors, ODbL
- Building outlines: OS OpenMap Local, contains OS data © Crown copyright and database right 2020 (Open Government Licence)
- Roofs and vegetation: LIDAR Composite First Return DSM 1 m, © Environment Agency copyright and/or database right 2022 (Open Government Licence)
- Ground heights: Terrain Tiles on AWS (Mapzen), including Environment Agency LiDAR
- Human base mesh, rig, skins, hair, clothes and shoes: MakeHuman, CC0
- Walking and running motion: Carnegie Mellon University Graphics Lab Motion Capture Database
- Engine: Godot, MIT
- Everything else (buildings, cars, textures, sound, music) is generated by the code here

People, shops and events are fictional, apart from Andertons Butchers, included by request. Building positions and ground heights are surveyed. Fronts, materials, window layouts and storey counts are generated by street, not copied from photographs. Estates built since the 2020 map use generated houses. In Grimsargh the streets, landmarks and ground are real and the houses are generated along each street; Mayhem Lodge is invented and copies no real house.
