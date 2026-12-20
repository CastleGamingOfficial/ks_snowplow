# Changelog - ks_snowplow

## v1.2.2
- Speed lock now uses mph: `Config.SpeedLimit.unit = 'mph'` (default) with 45 mph on highways and 25 mph on other roads. Set `unit = 'kmh'` to use km/h.

## v1.2.1
- Rebalanced payouts to be more realistic: route sections $30-45 (bonus $200-300), patrol paycheck $80-120 (bonus $120-200), bail $250, and booking prices $100-3,000.
- Fixed the speed lock not holding: it now also sets `SetEntityMaxSpeed` and clamps the forward speed every frame while above the cap (downhill and boosts no longer exceed it).
- Minimap route highlights now fall back to a circle around the checkpoint when no road segment is available (not streamed in yet or too long), and upgrade to the road segment once it is.

## v1.2.0
- Added a management boss menu: bosses of the job can hire nearby players and fire employees (online or offline, below their own grade).
- Added a locker room (personal or shared `ox_inventory` stash) and a job garage (take out or store the job's `Config.Vehicles` models).
- All three locations are set with coordinates in `Config.Management`; English and French strings included.

## v1.1.0
- Added a speed lock for the snowplow vehicles (the spawn names in `Config.Vehicles`, including the ATV): capped at 75 km/h on highways/freeways and 35 km/h on city streets.
- Added `Config.SpeedLimit` (limits, highway street patterns, exact street lists, extra models) and `client/speedlimit.lua`.

## v1.0.0
- Added a console version and update check against the latest public GitHub release, with the `ks_snowplow_version` command.
- Added `svConfig.VersionCheck`.

## v0.3.1
- Added a full French locale (`locales/fr.json`) covering menus, notifications, HUD, bookings, and webhook text.

## v0.3
- Added ATV sidewalk plowing: a Legion Square sidewalk route usable only with the Snowplow ATV (lower speed limits, driver-seat and speed checks on the server). The ATV cannot be used for road routes, patrol, or bookings.
- Added an experimental minimap/map overlay: each uncleared sector of an assigned route is highlighted on the minimap (nearest road segment) and disappears when the server accepts it. No GPS waypoint is set and nothing is drawn on the in-world road.
- Sectors can now be cleared in any order.
- Added `Config.RouteSettings` (`highlight`, `highlightColor`, `highlightWidth`).
- Added mocked tests for the sidewalk server logic and the route map client.
- Expanded documentation.
- First public release of this standalone repository.

## v0.2
- Added additional snowplow routes.
- Added business plow bookings (`/plowrequest`, `/plowjobs`) with escrowed payment, operator assignment, lot coverage, cancellation, and expiry refunds.
- Relocated depots and added a Grapeseed snowplow depot; moved the Sandy Shores plow location.

## v0.1
- Initial release: snowplow job with depots, vehicle selection, assigned routes, statewide road patrol, plow controls (raise, lower, angle), weather bonus, HUD, and bank payments.
