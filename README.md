# ks_snowplow

A snowplow operations resource for KnightshiftRP on **Qbox/QBX**: assigned road routes, ATV sidewalk routes, statewide road patrol, and business plow bookings.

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

Assigned road and sidewalk routes highlight the nearest road segment for each uncleared sector on the minimap and map. Sectors can be cleared in any order; each highlight and checkpoint blip disappears once the server accepts it. No GPS waypoint is set, and nothing is drawn on the in-world road.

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

## Configuration

- `config/shared.lua`: allowed jobs, target mode, speed limits, weather bonuses, routes, sidewalk, patrol and booking rules, vehicles and extras, controls, stations, `Config.RouteSettings`.
- `config/server.lua`: payouts, vehicle deposit, payment account, plate prefix, booking escrow account (`svConfig.BookingAccount`), optional Discord webhook.
- `locales/en.json`, `locales/fr.json`: English and French strings. Set the language with `setr ox:locale fr` in `server.cfg` (ox_lib falls back to English if a string is missing). Available: `en`, `fr`.

## Tests

Mocked Lua tests are in `tests/`. From the directory containing the `ks_snowplow` folder, run for example `lua5.4 ks_snowplow/tests/sidewalk_server.lua`.

## File layout

```text
ks_snowplow/
├── client/
│   ├── booking.lua
│   ├── main.lua
│   └── route_map.lua
├── config/
│   ├── server.lua
│   └── shared.lua
├── locales/
│   ├── en.json
│   └── fr.json
├── server/
│   ├── booking.lua
│   └── main.lua
├── tests/
└── fxmanifest.lua
```
