# The RUSH island (Match map)

The whole island is built from code when the match server starts, so there is nothing
to save in Studio and no Creator Store assets. It takes a few seconds; the Output window
prints `[RUSH] Terrain built in ...` and `[RUSH] Map built in ...` when it's done.

## What's on it

About 700 m across (radius 1260 studs), sized for 50 players. Real Roblox terrain with
rolling hills, a mountain, beaches, sea you can swim in, a lake, and roads joining every place.

| Place | What it is | Loot |
| --- | --- | --- |
| Old Town | Street grid, shops and houses (many two-floor), church, plaza, gas station | High |
| Megamart | Retail park: two-floor store facing a big car park, five shops, loading yard with lorries, diner, auto repair, garden centre with glasshouses, playground, used-car lot | High |
| Fort Rook | Walled base: watchtowers, barracks, hangar, command post, tank | High |
| Harbor | Quay, piers, boats, cranes, container yard, warehouses | Medium |
| Haybrook Farm | Barn with hay loft, silo, farmhouse, windmill, fields | Medium |
| Grit Quarry | Pit with rock spires, scaffolding, conveyor, trucks | Medium |
| Maple Grove | Suburb loop: 12 houses with gardens, playground | Medium |
| Timber Yard | Sawmill shed, log piles, plank stacks | Medium |
| Volt Station | Cooling towers, transformer yard, control building, pylons | Medium |
| Signal Hill | Radio mast on the mountain top (climb it for loot), bunker | Low (top: high) |
| Pinewood Camp | Tents and cabins in a thick pine forest, ranger lookout | Low |
| Sunny Sands | Beach huts, umbrellas, lifeguard towers, pier, hotel | Low |
| Gull Point | Lighthouse (climb it), keeper's cottage | Low |
| Mirror Lake | Lake with fishing cabins, jetty, rowboats | Low |

Between places: about 1,700 trees (oak, pine, birch) in woods and clearings, 1,400 bushes
you can hide in, boulders, fallen logs, ~60 cabins and sheds, 15 hamlets, farmsteads (house,
barn, silo, tractor, paddock), scrapyards, plant nurseries with glasshouses, water towers you
can climb, ruins, campsites, crate and hay stacks, roadside stops, power lines and abandoned
cars along the roads. Places have hard ground only in their built-up middle; their edges are
grass and trees, so they blend into the countryside.

Cars and lorries are snapped onto the real ground after the map is built, so their wheels
never sink.

### Real tree models (optional)

The trees are built from parts. To use real tree models instead: in the RUSH-Match place,
make a Folder called `TreeModels` in ServerStorage and drop free tree models from the Creator
Store into it (free ones only). Models with "pine", "oak" or "birch" in their name replace that
kind of tree; any others are used for every kind. Scripts inside them are removed.

## Houses

Every building has glass windows that smash when shot or hit with the Breaker (bullets carry
on through), and furniture: kitchens, dining tables, sofas and TVs downstairs, beds, desks and
bookshelves upstairs, shelving racks in shops and warehouses. Loot sits on the counters,
tables, beds and shelves rather than on the floor.

## Map screen

- Minimap in the bottom-right corner (no names, so it stays readable), only once you're on the
  flyover or the island.
- Press **M** (or the MAP button on the minimap) for the full map with every place name, the
  storm circles and where you are. Press M again to close.

## Where to change things

- `src/shared/MapLayout.luau`: where places, roads and big hills are, and the island size.
- `src/match/server/Map/Wilds.luau`: `COUNTS` at the top sets how many trees, bushes, rocks,
  cabins and so on are scattered around. Raise them for an even denser island.
- `src/match/server/Map/Places.luau`: one builder per place.
- `src/match/server/Map/Kit.luau`: buildings, trees, props and the colour palette.
- `src/match/server/Map/IslandTerrain.luau`: ground shape, water, terrain colours.
- `src/match/server/MapBuilder.luau`: lighting (time of day, haze, colour grading).
- `src/match/client/MapView.client.luau`: the minimap and the M map.
- `src/match/server/Breakables.luau`: breaking glass.

## Doors, stairs, warm-up island and airship (Dec 2026)
- Normal doorways (8 studs wide or less) get a real door: walk up and press E to open or close it (server/Doors.luau, Kit.door). Open doors don't collide.
- Stairs are 1 up / 1.1 along, so they take less room. Homes are a bit bigger (Old Town 20x22, Maple Grove 28-32 wide, cabins and hamlet houses larger).
- Warm-up island: terrain only below the grass, plus an invisible SafetyFloor, so nobody spawns in rock or falls through.
- Airship: players walk around the deck (solid, with invisible walls) and only leave by pressing Jump. Each client flies the airship from its StartPos/EndPos/StartTime attributes and carries its own character (client/Airship.client.luau).

## Gun lockers and The Armory

- **Hidden gun lockers** (server/GunLockers.luau, model Kit.gunLocker): 8 to 10 each game, inside buildings against a ground-floor wall, new random spots each game (at most one per place). Hold E for 3 seconds to open; each opens once and drops one Rare (65%) or Epic (35%) gun plus ammo. Tunables at the top of GunLockers.luau.
- **The Armory** (MapLayout place, Places.buildArmory): concrete bunker on the hill between Old Town and Volt Station. Four armory lockers inside, always Epic. Re-armed each round.
- Locker guns are normal floor loot, so the player's Gunsmith build applies when picked up.
- Locked houses are now rolled fresh every game (Kit.freshRng); the island layout itself stays the same (Kit.rng seed).

## Peeking, final kill replay, doors

- Shoulder peeking (server/Lean.luau, client/Lean.client.luau): hold Q / E with a gun out. Shots start from the leaned head; Weapons also checks bullets against leaning players' real head/chest.
- Final kill replay (server/KillCam.luau, client/KillCam.client.luau): keeps the last 6 s of positions and shots; when the winner made the last elimination, everyone watches it from over the winner's shoulder (slow motion at the end). Needs 2+ real players.
- No front door faces straight into another building: Kit.building turns a building round if its door would be blocked, and leaves out a home that would stand in front of another door (Kit.buildingRects / Kit.doorZones).

## Real terrain (Isle of Wight downs)

- Map/Elevation.luau holds a 192x192 height map from the open AWS Terrain Tiles (Terrarium z13; SRTM + national LiDAR/survey data): a 12 km square centred on 50.665 N, 1.30 W (the Isle of Wight's central chalk downs, the Medina valley and Arreton Down), squeezed onto the island (~4.6 m per stud), heights x1.35, mirrored north-south so the lake, beach and harbour sit low.
- IslandTerrain uses it instead of noise hills (small noise rolls stay for detail). Each place is levelled to the real ground around it (Signal Hill and The Armory are raised into hilltops if needed; the quarry stays 16 below its ground). Hills fade to the shore between 82% and 97% of the way to the coast.
- Road cuttings and embankments widen with the height difference (about 1 in 1.6) instead of a fixed 26-stud blend.
- Materials from the landform outside places: limestone/earth on scarps over 30 degrees, worn earth on banks over 20, lush grass and mud in valley bottoms, short grass on the high open tops.
- Woods follow the landform: denser in valleys and on scarps, sparse on the high downs (Wilds.forestDensity).
- To swap the landscape, regenerate the DATA string (two base64 chars per sample, (studs + 2) * 50).

## Camera, aiming, settings and sounds (2026-12-11)

- **Gun camera** (client/ShoulderCam.client.luau): with a gun out the camera sits over your shoulder on every device, you face where you look and a crosshair marks the middle of the screen. Shots go to the crosshair, so phone taps and controller aim work.
- **Aim down sights**: right mouse (hold or toggle), L2, or the AIM button on phones. Zooms in, slows look speed, and the server cuts spread to 40% (character attribute `Aiming`, remote `RushAim`).
- **SETTINGS button** (top left, client/SettingsPanel.client.luau + Settings.luau): shoulder side, camera distance, field of view, look and aim sensitivity, hold/toggle aim, and key bindings (peek Z/X, crouch C, swap shoulder V, reload R, map M). Saved per player in DataStore `RushSettings_v1` (server/PlayerSettings.luau). Roblox doesn't let games add options to its own Esc menu.
- **Sounds** (shared/Sounds.luau): gunshots heard by everyone (fade with distance), reload click, and footsteps by ground material for every character (client/Footsteps.client.luau). All free public Creator Store sounds; a Sound named Sparrow/Ranger/Thumper/Reload in ReplicatedStorage.GunSounds overrides one.
- **Car boots** (server/CarTrunks.luau): about 2 in 10 cars each game have a boot to search (hold E 1.5 s), dropping one gun and a little ammo.
- Opened gun lockers show as grey marks on both maps. Homes are 12% bigger (Kit.HomeScale), cars tilt to sit on slopes, floor-loot labels are sized in studs, kill feed is red, the top-right HUD shrinks on small screens (client/HudScale.luau).
- Round 2 fixes: Harbor flanks filled (container block, site offices, lorry, forklifts, pallets, lamps; own Random so nothing else moves), crouch works on the warm-up island and airship deck, mouse wheel zooms (Settings "Mouse wheel": Zoom/Items; with a gun it changes camera distance), storm starts at the drop so the next circle always shows, bots on the leaderboard (ReplicatedStorage.BotStats), a bot wins if it outlasts every player, results screen shows placement "of N" with stat tiles, no eliminations count on the warm-up island. Performance: floor loot has no PointLights now, small/decor parts don't cast shadows, bots turn with an AlignOrientation.
- Sprint (client/Sprint.client.luau): Left Shift / L3 / SPRINT button, 1.5x walk speed, stamina bar above the shield; Roblox Shift Lock is off (DevEnableMouseLock). Loot can't be picked up through floors, roofs or walls (Loot.canReach on the server, client/LootSight.client.luau hides the prompt).

## Polish pass (houses, cars, roads, terrain, trees, glass)
- Homes are 30% bigger where they fit (15% if 30% would overlap something), with plinths, trims, shutters, porch posts, lamps, gutters, chimneys, window boxes and the odd satellite dish.
- Cars: wipers, seals, indicators, exhausts, fuel flaps, aerials, roof bars and rust patches.
- Roads: gravel shoulders, round pads at the joins (no gaps on bends), repair patches and worn tyre tracks. Ragged dirt and gravel verges in the terrain.
- Terrain: shingle along parts of the shore, chalk and slate mixed on steep scarps, limestone outcrops on steep slopes, small wildflower patches in the meadows.
- Trees: oaks have a dark inner core and rounder outer clumps, pines have dense dark filler in each tier and a flared base, birches have side branches.
- Glass plays a shatter sound when smashed or shot.

## Legendary guns and a more detailed map
- Legendary (gold) is a 5th rarity that is never rolled: exactly 2 or 3 are placed each match at random good loot spots at least 400 studs apart, with a soft gold glow (Items.LegendaryPerGame, Loot.spawnFromSpots).
- The map and minimap now show every building outline and crisp roads (ReplicatedStorage.MapDetail, JSON from MapBuilder), hill shading (upper-case cells = shaded slopes) and a finer grid (MapGridSize 150).

## Adding your own things (RUSH-Match place)

| What | Where | What happens |
|---|---|---|
| Trees | ServerStorage > TreeModels | Replace the built-in trees. Name with "pine", "oak" or "birch" to replace that kind. |
| Houses | ServerStorage > HouseModels | Replace the built-in homes (random one per home plot), turned and sized to the plot. Loot on their floors, glass windows break, door parts walk-through. Shops/warehouses stay built-in. |
| Rocks | ServerStorage > RockModels | Replace the built-in rocks everywhere (sized to each rock, random turn). |
| Cars | ServerStorage > CarModels | Replace the built-in parked cars (turned, sized, set on the ground). Scenery only. |
| Gun looks | ServerStorage > GunModels | Name exactly Sparrow, Ranger, Thumper or Breaker. Look only. |
| Houses, props, anything | Workspace > MyBuilds | Kept in every match. Generated trees/buildings keep clear and they show on the map. A Part named `LootSpot` inside = a loot spot (optional text attribute Tier: low/medium/high/vault). |

Scripts inside added models are removed when the match starts. Never put things in RushMap (rebuilt every match).

To see the island while editing, use the RUSH toolbar plugin (Plugins tab): **Show island** / **Hide island**. The preview is never saved. Build it with `rojo build plugin.project.json --plugin RushMapPreview.rbxm`.

## Performance
- The map and minimap are one image (EditableImage) instead of thousands of frames; falls back to merged frames.
- Workspace streaming: min radius 256, target 1024, Opportunistic stream-out (match.project.json). Trees, cars, props and houses are Atomic models, so they appear whole.
- Map parts have CanTouch off.

## Old Town and Maple Grove rebuilt (2026-12-12)

Both places now have their own layout instead of a grid or a ring of houses.

- `Map/Streets.luau`: helpers for towns on winding streets. Streets are lists of points;
  `Streets.frontage` lines a street with buildings facing it and never puts one on a street or in
  another building. Also ruins, burnt-out shells, ivy, climbable towers with stairs, scaffolding,
  ladders (TrussParts), dead trees, weeds and rubble.
- `Map/OldTown.luau` (Style "Rundown"): winding high street through a cobbled market square with a
  climbable clock tower; St. Ashby's church with a bell tower, caved-in roof and graveyard with a
  crypt; Ashford Mill with its chimney; the station with a stranded train; school, bus depot, fire
  station; an army checkpoint at the east end; quiet closes of old houses, some burnt or ruined.
- `Map/MapleGrove.luau` (Style "Posh"): gated estate with a tree-lined avenue of big villas (drives,
  hedges, pools), the Crescent, Willow Close, a country club with pool and tennis court, Hilltop Manor
  (vault loot on the top floor, helipad with a helicopter), a hedge maze with a prize in the middle,
  an ornamental pond with a gazebo, and a golf green.

Houses and shops still come from `Kit.building`, so free models in
`ServerStorage > PlaceModels > <place> > Houses / Shops / Cars` replace them automatically.
