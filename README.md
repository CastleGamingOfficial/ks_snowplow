# ks_snowplow

A snowplow operations resource for KnightshiftRP on **Qbox/QBX** (v1.2.2): assigned road routes, ATV sidewalk routes, statewide road patrol, and business plow bookings.

See [CHANGELOGS.md](CHANGELOGS.md) for release history.

## Requirements

- FiveM server with [Qbox/QBX](https://github.com/Qbox-project) (`qbx_core`)
- [ox_lib](https://github.com/overextended/ox_lib)
- Snowplow vehicle models (the vehicle extras rely on the naming of the configured custom vehicles; update `Config.Vehicles` and the extra indexes if yours differ)
- Optional: `ox_target` (default target mode; text UI is the fallback), `qbx_vehiclekeys`, Renewed-Weathersync (snow weather payout multiplier)

## Installation

1. Copy this folder into your server's `resources` directory as `ks_snowplow`.
2. Start it after its dependencies:

   ```cfg
   ensure ox_lib
   ensure qbx_core
   ensure ks_snowplow
   ```

3. Add the `snowplow` job (or use `tow` / `trucker`) in QBX, unless `Config.Job.requireJob` is disabled.

## Adding the jobs to QBX and qbx_cityhall

Snowplow works with the `snowplow`, `tow` and `trucker` jobs (`Config.Job.allowedJobs`). Jobs are defined in two places, and names must be lower case.

**1. Define the job and ranks** in `qbx_core/shared/jobs.lua` (the file that holds the ranks). `tow` and `trucker` already exist in default QBX, so only add `snowplow` unless you want to change them:

```lua
['snowplow'] = {
    label = 'Snowplow Operations',
    defaultDuty = true,
    offDutyPay = false,
    grades = {
        [0] = { name = 'Trainee', payment = 50 },
        [1] = { name = 'Operator', payment = 75 },
        [2] = { name = 'Senior Operator', payment = 100 },
        [3] = { name = 'Supervisor', payment = 125 },
        [4] = { name = 'Manager', isboss = true, bankAuth = true, payment = 150 },
    },
},
```

Edit the labels, rank names and pay to suit your server. The resource only checks the job name and duty status, so any ranks work. `requireDuty = true` needs the player on duty; `defaultDuty = true` puts new hires on duty.

**2. Let players take it at City Hall** by adding it to the `employment.jobs` list in `qbx_cityhall/config/shared.lua` (`tow` and `trucker` are normally listed already):

```lua
employment = {
    enabled = true,
    jobs = {
        unemployed = 'Unemployed',
        snowplow = 'Snowplow Operator',
        tow = 'Tow Truck',
        trucker = 'Trucker',
    },
},
```

The key must match the job name in `jobs.lua`; the value is the label shown in the menu. Remove an entry if you want that job whitelisted (set by staff or a boss menu only). To limit snowplow to specific jobs, edit `Config.Job.allowedJobs`. Restart `qbx_core` and `qbx_cityhall` (or the server) afterwards.

## How it works

### Player flow

1. Go on duty with an allowed job and visit a snowplow depot.
2. Open the depot menu and select a snowplow unit (a deposit is taken and refunded on return).
3. Choose an assignment: a regional route, statewide road patrol, or a sidewalk route (ATV only).
4. Raise, lower, or angle the plow with the controls and drive within the plowing speed limits.
5. Meet the route or patrol requirement and return to a depot to finish.

### Assignment modes

| Mode | Behavior |
|---|---|
| Assigned route | Sequence of road checkpoints, snapped to nearby road nodes. Each cleared section pays a random amount in its configured range. |
| Sidewalk route | Snowplow ATV clears sidewalk checkpoints at a lower speed, then returns to a depot. Pays the configured section and completion amounts. |
| Statewide road patrol | Clear unique road grid cells across San Andreas. Each cell has a cooldown before it can pay again. |

The server validates everything: job and duty, vehicle ownership, distance to each checkpoint, driver seat and speed (sidewalks), and prevents repeat payment for the same section or recently cleared patrol cells.

### Minimap route highlights (experimental)

Assigned road and sidewalk routes highlight the nearest road segment for each uncleared sector on the minimap and map. If no road segment is available yet (not streamed in, or too long), a circle around the checkpoint is shown instead and upgraded to the road segment once it loads. Sectors can be cleared in any order; each highlight and checkpoint blip disappears once the server accepts it. No GPS waypoint is set, and nothing is drawn on the in-world road.

Limitations: the game may not load distant road nodes until you are closer, and a nearby segment does not represent the entire route. Sidewalk coordinates (Legion Square) are approximate and may need adjusting. Patrol and bookings have no overlay.

Set `Config.RouteSettings.highlight = false` to show only checkpoint blips; `highlightColor` and `highlightWidth` tune the look.

### Sidewalk plowing

The Snowplow ATV is reserved for sidewalk routes (not road routes, patrol, or bookings). Drive through each checkpoint in any order at the configured sidewalk speed, then return to a depot. Configure it under `Config.Sidewalk`. Clearing records progress and plays the spray effect; it does not remove GTA's snow or create snowbanks.

### Business plow bookings

- `/plowrequest`: choose a lot size, set a payment, and optionally book a specific on-duty operator. Payment is taken from the bank up front and held in escrow.
- `/plowjobs` (or **Booked Plow Jobs** in the depot menu): operators accept a job and drive an eligible road snowplow over the lot until coverage is met, then receive the escrowed payment.
- Requests can be cancelled for a full refund until an operator accepts. Unaccepted requests expire after `Config.Booking.expireMinutes` and are refunded (pending refunds for offline players are held in memory only).

### Controls

| Action | Default key |
|---|---|
| Raise plow | `NUMPAD8` |
| Lower plow | `NUMPAD2` |
| Angle plow left | `NUMPAD4` |
| Angle plow right | `NUMPAD6` |

## Version check

The console prints the version and whether a newer public release exists on start, re-checks every `intervalHours`, and `ks_snowplow_version` checks on demand. Configure with `svConfig.VersionCheck`.

## Speed lock

Vehicles whose spawn name is listed in `Config.Vehicles` (plus `Config.SpeedLimit.extraModels`) are physically limited while a player drives them: **45 mph on highways, freeways and interstates, 25 mph on every other road**. The cap is applied with `SetVehicleMaxSpeed` and `SetEntityMaxSpeed`, and the forward speed is clamped every frame while above it, so players cannot exceed it (downhill and boosts included). It is removed when they leave the vehicle. Other vehicles are never limited.

Highways are detected by street name: a street whose name contains any entry of `highwayPatterns` ('fwy', 'freeway', 'hwy', 'highway', 'route', 'interstate') is a highway. Add exact names to `highwayStreets` or `cityStreets` to override. Configure `unit` (`'mph'` by default, or `'kmh'`), `highway`, `city`, `enabled` and `extraModels` under `Config.SpeedLimit` in `config/shared.lua`; set `enabled = false` to turn it off. Moving from a highway onto a city street brings the vehicle down to the lower cap.

## Management: boss menu, locker room and garage

Each job has three extra locations, set in `Config.Management` in `config/shared.lua`. Stand where you want one in-game, copy your coordinates and paste them into its `coords` (and `garage.spawn` for the vehicle spawn point). Restart the resource afterwards.

| Location | Who can use it | What it does |
|---|---|---|
| Boss menu (`bossMenu`) | Bosses of `Config.Management.job` (the job's boss grade, `isboss` in `qbx_core` jobs) | **Hire** a nearby player (starts at `hire.grade`, within `hire.maxDistance` of the boss) or **fire** an employee. Bosses cannot fire themselves or anyone of equal or higher grade. |
| Locker room (`locker`) | Members of the job | Opens an `ox_inventory` stash: one per player (`personal = true`) or one shared stash. Set `slots` and `weight`. |
| Job garage (`garage`) | Members of the job (on duty if the job requires duty) | Take out any vehicle in `Config.Vehicles`, or store the one you took out (it must be within `returnDistance` of the garage). One garage vehicle per player; it is removed if they disconnect. |

Set `enabled = false` on `Config.Management` or on any single location to turn it off, and remove a `blip` line to hide its map blip. The garage is separate from the depot shift flow, and the speed lock applies to its vehicles. Requirements: `ox_inventory` for the locker room, and a `qbx_core` that provides `AddPlayerToJob`, `RemovePlayerFromJob`, `SetPlayerPrimaryJob` and `GetGroupMembers`.

Give your boss grade `isboss = true` in `qbx_core/shared/jobs.lua` (see the job setup section above).

## Customizing depots, vehicles, routes and bookings

Everything below lives in `config/shared.lua` (payouts are in `config/server.lua`). Edit the file, save, then run `ensure ks_snowplow` (or restart the server). Each entry is a plain Lua table: copy an existing block to add one, delete a block to remove one. Every `id` must be unique.

### Depot locations (`Config.Stations`)

```lua
{
    id = 'ls_legion',                                  -- unique id
    label = 'LS Snowplow Depot (Downtown)',            -- name shown on the map and menu
    pedCoords = vector4(109.40, -1088.81, 29.30, 349.0), -- where the depot ped/target stands (x, y, z, heading)
    vehicleSpawn = vector4(116.60, -1080.12, 29.19, 338.1), -- where the plow appears
    pedModel = 's_m_y_construct_01',                   -- any ped model
},
```

To move a depot, stand where you want it in-game, copy your coordinates (for example with `/coords` or `/vector4` from your dev tools), and paste them into `pedCoords` and `vehicleSpawn`. Keep the spawn point clear of walls and other objects. Add a block for a new depot. Operators can finish at any depot.

### Usable vehicles (`Config.Vehicles`)

```lua
{ model = 'cxt1', label = 'HVY CXT Snowplow', description = 'Medium Commercial Utility Plow', plowExtra = 1, angleExtras = { left = 2, right = 3 } },
```

- `model` is the spawn name of any plow vehicle streamed on your server.
- `label` and `description` appear in the vehicle menu.
- `plowExtra` is the vehicle extra number that shows the plow blade, and `angleExtras` are the extras for the left and right angled blade. They depend on your vehicle pack. Leave them out if your model has a fixed plow.
- If you swap in your own plow models, check their extras with a vehicle tool and set these numbers to match.
- The sidewalk vehicle (`Config.Sidewalk`) must also be listed here.

### Road routes (`Config.Routes`)

```lua
{
    id = 'city_ls',
    label = 'Downtown Los Santos & Vinewood',
    description = 'Clear major avenues...',
    maxSpeed = 55,           -- speed limit for this route (unit set by Config.Speed.useKmh)
    points = { vector3(220.64, -1010.81, 29.22), vector3(307.47, -1033.60, 29.03) },
},
```

`points` are the checkpoints, driven in order. They snap to the nearest road, so they only need to be roughly on the road. Add, remove or reorder points to change a route, or add a block for a new route.

### Sidewalk route (`Config.Sidewalk`)

Set the ATV `vehicleModel`, the `clearRadius` and the `minSpeed`/`maxSpeed` limits. Each entry in `routes` has its own `points` (checkpoints, driven in any order); copy a block to add a sidewalk route. The included Legion Square coordinates are approximate, so check them in-game and adjust.

### Patrol, bookings and speed

- `Config.RoadPatrol`: `cellSize`, `cooldownMinutes` before a cell pays again, `sectionsPerPaycheck`, and `maxShiftSeconds`.
- `Config.Speed`: units (`useKmh`) and the `min`/`max` plowing speeds.
- `Config.Booking`: command names, price limits, request expiry, active requests per player, and the `lotSizes` list (radius and required coverage). Add a size by copying a `lotSizes` block.
- `Config.Job.allowedJobs`: which jobs can plow. Add or remove job names here.
- `Config.Controls`: plow keys. `Config.Blips` and `Config.HUD`: map icons and the on-screen HUD.

### Payouts (`config/server.lua`)

`RouteSectionPay`, `RouteBonusPay`, `PatrolIntervalPay` and `PatrolBonusPay` are `{ min, max }` ranges. `Account` is the account paid, `Bail` is the refundable deposit (0 disables it), and `BookingAccount` is the account used for booking payments.

## Configuration

All options are plain Lua tables you can edit without touching the scripts. Restart the resource (`ensure ks_snowplow`) after changes.

### `config/shared.lua`

| Option | What it controls |
|---|---|
| `Config.ServerName` | Server name used in branding. |
| `Config.Job` | `requireJob`, `allowedJobs` (add any job name), `requireDuty`, `alwaysShowBlip`. |
| `Config.Target` | `'ox_target'`, `'qb-target'`, or `'textui'`. |
| `Config.Speed` | `useKmh` (false = mph), plowing `min` and `max` speed. |
| `Config.WeatherBonus` | `enabled` and pay `multiplier` during snow (Renewed-Weathersync). |
| `Config.RoadPatrol` | `enabled`, `cellSize`, `cooldownMinutes`, `sectionsPerPaycheck`, `minSectionsToFinish`, `maxShiftSeconds`. |
| `Config.RouteSettings` | `clearRadius`, and the minimap overlay: `highlight` (on/off), `highlightColor`, `highlightWidth`. |
| `Config.Sidewalk` | `enabled`, ATV `vehicleModel`, `clearRadius`, `minSpeed`/`maxSpeed`, and sidewalk `routes` (checkpoints). |
| `Config.Particles` | Spray effect `enabled`, `asset`, `effect`, `scale`. |
| `Config.HUD` | `enabled` toggles the on-screen HUD. |
| `Config.Blips` | Sprite, color, and scale for depot, checkpoint, return, and vehicle blips. |
| `Config.Vehicles` | Plow models, labels, and `plowExtra` / `angleExtras` indexes for your vehicle pack. |
| `Config.Management` | Boss menu, locker room and garage: `job`, `hire`, and the `bossMenu`/`locker`/`garage` locations. |
| `Config.SpeedLimit` | Speed lock: `enabled`, `unit` (`mph`/`kmh`), `highway`/`city` speeds, `highwayPatterns`, `highwayStreets`, `cityStreets`, `extraModels`. |
| `Config.Controls` | `raise`, `lower`, `left`, `right` keys. |
| `Config.Stations` | Depots: coordinates, labels, and vehicle spawn points. |
| `Config.Routes` | Road routes: id, label, description, `maxSpeed`, and `points`. Add your own routes. |
| `Config.Booking` | `enabled`, `requestCommand`, `jobsCommand`, `expireMinutes`, `maxActivePerPlayer`, `price` range, `cellSize`, `minSpeed`, `lotSizes` (radius and required coverage). |

### `config/server.lua`

| Option | What it controls |
|---|---|
| `svConfig.Webhook` / `WebhookName` / `WebhookColor` | Discord shift logs; leave `Webhook` empty to disable. |
| `svConfig.Account` | Payout account: `'cash'`, `'bank'`, or `'crypto'`. |
| `svConfig.Bail` | Refundable vehicle deposit (`0` disables). |
| `svConfig.PlatePrefix` | 4-character plate prefix. |
| `svConfig.RouteSectionPay` / `RouteBonusPay` | Pay ranges per route section and completion bonus. |
| `svConfig.PatrolIntervalPay` / `PatrolBonusPay` | Pay ranges for patrol paychecks and the completion bonus. |
| `svConfig.BookingAccount` | Account bookings are paid from (held in escrow). |
| `svConfig.VersionCheck` | Console version/update check (`enabled`, `intervalHours`). |

### Locales

`locales/en.json` and `locales/fr.json` hold all UI text. Set the language with `setr ox:locale fr` in `server.cfg` (falls back to English). Copy `en.json` to add another language.

## Tests

Mocked Lua tests are in `tests/`. From the directory containing the `ks_snowplow` folder, run for example `lua5.4 ks_snowplow/tests/sidewalk_server.lua`.

## Layout

```text
ks_snowplow/
├── client/        speedlimit.lua, management.lua, main.lua, route_map.lua, booking.lua
├── config/        shared.lua, server.lua
├── locales/       en.json, fr.json
├── server/        main.lua, booking.lua, management.lua, version.lua
├── shared/        speedlimit.lua
├── tests/         route_map_client.lua, sidewalk_server.lua
└── fxmanifest.lua
```
