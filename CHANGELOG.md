# Changelog

All notable changes to **WanderCraft** are recorded in this file and tracked via Git commits.

## [1.0.0] - 2026-12-19
- Connect real-time FlightAware global flight radar (removing all fake fallback times) and enable real Apple Intelligence On-Device FoundationModels LLM + OpenRouter Hong Kong Free Cloud AI

## [0.9.0] - 2026-12-19
- Add iPhone Home Screen & Lock Screen Next-Stop Widget (WanderCraftWidgetExtension) with instant offline Keychain sync, time-aware progression, and 1-tap stop check-off

## [0.8.1] - 2026-12-19
- Enable live Hong Kong Cloud Firestore sync, embed slim trip packet in QR codes, and polish compact-screen UI

## [0.8.0] - 2026-12-19
- Add Shared Trips with Friends (Invite Code, QR Code, Deep Link Co-Editing, Travel Buddies, Per-Person Budget, and Smart Splitwise Expense Settlement)

## [0.7.1] - 2026-12-19
- Embed official WanderCraft Google iOS OAuth Client ID and URL scheme for zero-setup 1-tap Sign in with Google

## [0.7.0] - 2026-12-19
- Add zero-cost native Sign in with Google (OAuth 2.0 + PKCE) with Google profile badge and per-account trip persistence

## [0.6.0] - 2026-12-19
- Add 4-tier automatic Flight Number Lookup (Airline Timetables + Gemini Web Search + ADSBdb Open Aviation + optional AirLabs Live Terminal/Gate API) with auto-time & destination sync

## [0.5.1] - 2026-12-19
- Add Semantic Versioning automation, Xcode build sync, and in-app version display in Settings

## [0.5.0] - 2026-12-19
### Fixed & Improved
- Removed forced step-by-step "Start Trip / Check-In" modal wizard; unified the expandable live route map directly inside `TripDetailView` for natural on-demand travel usage.
- Added on-demand single-leg route & turn-by-turn directions (`OnDemandLegRouteSheet`) when tapping transit leg pills or per-stop navigation buttons.
- Fixed `Thread 1: Hit program assert` on physical iPhones under Xcode debugger by switching MapKit styles to flat street elevation, disabling Metal GPU validation in the shared scheme, replacing `GeometryReader` inside `TravelPhotoView`, and consolidating `CLLocationManager` into `LocationPermissionHelper.shared`.

## [0.4.0] - 2026-12-19
### Added
- **Funliday-Style Route & Stay-Time Optimizer** (`RouteOptimizerService`):
  - **Dump My Places** batch workflow (multi-pick, live map search, or paste raw list of place names).
  - Multi-day spatial clustering + **2-Opt Shortest Smooth Path** solver to eliminate zig-zag backtracking.
  - Interactive **Stay Duration (`逗留時間`)** `-15m / +15m` stepper & slider that automatically ripple-updates all downstream arrival/departure times and real `MKDirections` travel durations.
  - Sky-blue street-following route polylines (`1 → 2 → 3`), `Overview | Day 1 | Day 2` underlined tabs, and warm peach `Optimize Trip` action pill.

## [0.3.0] - 2026-12-19
### Added
- **Prompt-First Live AI Web-Research Concierge** (`AIPlannerHomeView`, `AITravelService`):
  - Enter **Destination + Days + Outbound/Return Flight Schedule** to research top local `MUST-EAT` and `MUST-PLAY` recommendations online.
  - Supports Google Gemini `google_search` live web grounding (with in-app Safari source reader) plus geo-fenced Wikipedia GeoSearch & regional Apple MapKit discovery.
  - Strict **42 km destination geo-fence** (`MapSearchService.isWithinCityRadius`) preventing cross-city mismatches (e.g. keeping Da Nang plans strictly within Da Nang / Hoi An).
  - Flight-aware Day 1 arrival (+90m buffer) and Final Day airport cutoff (-3h buffer) scheduling.

## [0.2.0] - 2026-12-19
### Added
- Curated recommendations and starter 3-day itinerary for **Da Nang, Vietnam** (Bánh Xèo Bà Dưỡng, Marble Mountains, My Khe Beach, Lady Buddha, Cộng Cà Phê, Hoi An Lantern Old Town, Dragon Bridge, Mì Quảng 1A).
- Streamlined UI layout, editorial theme tokens (`WCTheme`), cached photo loader (`TravelPhotoView`), and 100% in-app map & nearby POI exploration.

## [0.1.0] - 2026-12-19
### Added
- Initial SwiftUI Xcode project (`WanderCraft.xcodeproj`) with data models, local persistence (`TravelStore`), Apple MapKit search, and AI Engine settings.
