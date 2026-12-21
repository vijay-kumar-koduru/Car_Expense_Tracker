# Car Expense Tracker AI

A multi-app Flutter repository. Each app lives in its own top-level folder with its source code, assets, build script, config, and signing key.

## Repository Layout
```text
.
├── .github/workflows/apk.yml   # Shared GitHub Actions builder
├── README.md                   # Repo guide
└── car_expense_tracker_ai/     # Roadwise Flutter app
    ├── assets/                 # Images and bundled assets
    ├── lib/                    # Dart source
    ├── scripts/build_apk.sh    # App build script
    ├── build.config.sh         # App name & Flutter project ID
    ├── pubspec.yaml            # Dependencies & assets
    ├── signing.jks             # Release signing key
    └── README.md               # Roadwise app guide


---

### `car_expense_tracker_ai/README.md` (Roadwise App)

```markdown
# Roadwise

Multi-vehicle fuel and ownership expense tracker (formerly CarLog) for cars, bikes, scooters, and bicycles. Each vehicle has its own entries, stats, reports, and reminders.

## Key Features
- **Home Dashboard:** Daily, weekly, monthly, yearly, and all-time spend; YTD/lifetime totals, fuel economy, cost/km, odometer/range, and color-coded reminders.
- **Categories (read-only):** Fuel, Toll, Service, Wash, Insurance, IRA Connect, Accessory, and Purchase. *(Add, edit, or delete entries from **Expenses**.)*
- **Fuel & Service:** Log total price, litres, price/L, odometer, full-tank status, and comma-separated serviced parts (shown as expandable lists).
- **Analytics:** Period-filtered spending charts, category totals, and next-month estimates based on the last 3 calendar months.
- **Vehicles & Customization:** Add/rename/switch vehicles from the top bar; customize theme (light/dark/system), accent color, font, and text size.

## Get the APK
- **GitHub Actions (no installs):** Go to **Actions → Build app APKs → Run workflow**, then download `car_expense_tracker_ai-apk`.
- **Local Build:** Install Flutter and the Android SDK, then run `./scripts/build_apk.sh` from this folder.

## Backup & CSV Format
- **Backup/Restore:** Export all vehicles to one CSV (Google Drive or local storage). Restore replaces current data; Import appends without replacing and skips duplicates. Back up before installing differently signed APKs.
- **Dates:** `YYYY-MM-DD` (`amount` = total in ₹, `price` = fuel price/L). Legacy 8-column CSVs are still supported.
```text
type,date,amount,note,odo,price,tolls,due,vehicleId,vehicleName,vehicleType,litres,fullTank,parts
