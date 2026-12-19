# WanderCraft — Travel Recommendations & Custom Itinerary iOS App

Built with **SwiftUI**, **MapKit**, and **Observation** for iOS 17+.

## Key Features

1. **Explore High-Recommendation Spots (`ExploreView`)**
   - **Built-in Curated Top Picks**: Editor-curated spots across Tokyo, Kyoto, Seoul, Hong Kong, London, and Paris with ratings, review counts, insider tips, best time to visit, and budget estimates.
   - **Personalized `% Match` Score**: Dynamically computes recommendation match scores based on your **Traveler DNA** (favorite categories, pace, and budget).
   - **Category & Destination Filtering**: Filter by *Food & Dining*, *Photo Spots*, *Hidden Gems*, *Culture & Art*, *Nature & Views*, and *Cafes & Shops*, or switch between **Cards View** and **Interactive Apple Map View**.
   - **Live Apple MapKit Search**: Search any restaurant, attraction, cafe, or landmark worldwide in real time—no API key required.
   - **1-Tap Add to Itinerary**: Add any spot directly into a specific Trip & Day with time slot, priority badge, budget, and notes.

2. **Custom Day-by-Day Itinerary Builder (`TripsView` & `TripDetailView`)**
   - Create multiple trips with optional smart auto-fill from high-match spots.
   - Interactive **Day Route Map** with numbered pins and route polylines (`MapPolyline`).
   - **Drag-and-Drop Reordering**, swipe actions, visited checkmarks, and full stop customization (time slot, day transfer, notes, budget, Must-Visit priority).
   - **1-Tap Optimize Route**: Nearest-neighbor geographic route sorting + automatic time-slot scheduling.

3. **Saved Wishlist (`SavedPlacesView`)**
   - Heart your favorite spots while browsing and add them to trips later.

4. **AI Curator & Preferences (`SettingsView`)**
   - Works 100% out-of-the-box with Built-in Curated Spots + Apple MapKit.
   - Optional **AI Engine Settings** supporting **Google Gemini API** (`gemini-2.5-flash`) or **OpenAI-compatible** keys with live connection testing, unlocking AI custom place discovery and full multi-day AI itinerary generation.

## Open & Run in Xcode

1. Open `WanderCraft.xcodeproj` in Xcode.
2. Choose any iPhone Simulator (iOS 17.0+) or your iPhone device.
3. Press **Cmd + R** (`⌘R`) to build and run.
