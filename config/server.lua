svConfig = {}

-- Optional Discord webhook URL for completed KnightshiftRP snowplow shift logs (leave blank to disable)
svConfig.Webhook = ''
svConfig.WebhookName = 'KnightshiftRP DOT'
svConfig.WebhookColor = 3447003

svConfig.Account = 'cash' -- 'cash' | 'bank' | 'crypto'
svConfig.Bail = 250       -- Refundable deposit taken on shift start (0 to disable)
svConfig.PlatePrefix = 'KSRP' -- 4-char prefix + 4 digits

-- Assigned Route payouts
svConfig.RouteSectionPay = { min = 30, max = 45 }     -- Paid per road checkpoint cleared
svConfig.RouteBonusPay = { min = 200, max = 300 }     -- Paid when returning the truck after a route

-- Statewide Road Patrol payouts
svConfig.PatrolIntervalPay = { min = 80, max = 120 }   -- Paid every Config.RoadPatrol.sectionsPerPaycheck cells
svConfig.PatrolBonusPay = { min = 120, max = 200 }     -- Paid when returning the truck after meeting quota

-- Business plow bookings
svConfig.BookingAccount = 'bank' -- Account the requester pays from (held in escrow until the job ends)

-- Console version/update check against the latest public GitHub release
svConfig.VersionCheck = {
    enabled = true,
    repo = 'CastleGamingOfficial/ks_snowplow',
    intervalHours = 6, -- Re-check interval; only prints again when an update is available
}
