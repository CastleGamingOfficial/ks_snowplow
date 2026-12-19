# ks_snowplow

A snowplow operations resource for KnightshiftRP on **Qbox/QBX**: assigned road and sidewalk routes, statewide road patrol, and business plow bookings.

Requires [ox_lib](https://github.com/overextended/ox_lib) and `qbx_core`.

## Installation

1. Copy this folder into your server's `resources` directory as `ks_snowplow`.
2. Start it after its dependencies:

   ```cfg
   ensure ox_lib
   ensure qbx_core
   ensure ks_snowplow
   ```

3. Add the `snowplow` (or allowed `tow`/`trucker`) job to QBX if not present.

## Player flow

1. Go on duty with an allowed job and visit a snowplow depot.
2. Select a snowplow unit, then choose a regional route, statewide patrol, or a sidewalk route (Snowplow ATV only).
3. Raise, lower, or angle the plow with the configured controls.
4. Complete the route requirement and return to a depot to finish.

Route sectors are highlighted on the minimap (experimental) and clear as you complete them. Highlights never draw on the in-world road.

## Configuration

- `config/shared.lua`: jobs, plowing limits, weather bonuses, routes, sidewalk routes, patrol/booking rules, vehicles, controls, stations, `Config.RouteSettings`.
- `config/server.lua`: plates, payouts, account, bail, optional Discord webhook.

Vehicle extras rely on the naming of the configured custom vehicles; update `Config.Vehicles` if your model differs.

Mocked tests live in `tests/`; run them from the directory containing the `ks_snowplow` folder, e.g. `lua5.4 ks_snowplow/tests/sidewalk_server.lua`.

Development happens in the private KnightshiftScripting repository; this repository is the public release mirror.
