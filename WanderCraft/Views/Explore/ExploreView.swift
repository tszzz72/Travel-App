import SwiftUI
import MapKit

enum ExploreViewMode: String, CaseIterable, Identifiable {
    case list = "List"
    case map = "Map"

    var id: String { rawValue }
}

struct ExploreView: View {
    @Environment(TravelStore.self) private var store
    @State private var selectedCity: String = "Da Nang"
    @State private var selectedCategory: PlaceCategory? = nil
    @State private var viewMode: ExploreViewMode = .list
    @State private var searchText: String = ""

    @State private var selectedPlaceForDetail: RecommendedPlace? = nil
    @State private var selectedPlaceForQuickAdd: RecommendedPlace? = nil
    @State private var showAIDiscoverSheet: Bool = false
    @State private var previewedMapPlace: RecommendedPlace? = nil
    @State private var exploreMapStyle: InAppMapStyleOption = .standard
    @State private var fullMapExplorerPlace: RecommendedPlace? = nil

    private var displayedPlaces: [RecommendedPlace] {
        var combined = store.curatedAndDiscoveredPlaces

        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            for mapItem in store.liveMapResults {
                if !combined.contains(where: {
                    $0.name.caseInsensitiveCompare(mapItem.name) == .orderedSame &&
                    $0.city.caseInsensitiveCompare(mapItem.city) == .orderedSame
                }) {
                    combined.append(mapItem)
                }
            }
        }

        let filtered = combined.filter { place in
            let matchesCity = selectedCity == "All Cities" ||
                place.city.caseInsensitiveCompare(selectedCity) == .orderedSame
            let matchesCategory = selectedCategory == nil || place.category == selectedCategory
            let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesQuery = q.isEmpty ||
                place.name.localizedCaseInsensitiveContains(q) ||
                place.city.localizedCaseInsensitiveContains(q) ||
                place.neighborhood.localizedCaseInsensitiveContains(q) ||
                place.summary.localizedCaseInsensitiveContains(q)

            if place.source == .mapKit && !q.isEmpty {
                return matchesCategory
            }
            return matchesCity && matchesCategory && matchesQuery
        }

        return filtered.sorted { a, b in
            let sA = store.personalizedScore(for: a)
            let sB = store.personalizedScore(for: b)
            return sA != sB ? sA > sB : a.rating > b.rating
        }
    }

    var body: some View {
        ZStack {
            WCTheme.canvas.ignoresSafeArea()

            VStack(spacing: 0) {
                cleanHeader

                if viewMode == .map {
                    inAppExploreMapView
                        .padding(.horizontal, 12)
                        .padding(.bottom, 78)
                } else {
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 16) {
                            if store.isSearchingMap {
                                HStack(spacing: 8) {
                                    ProgressView()
                                    Text("Searching places...")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(WCTheme.secondaryInk)
                                }
                                .padding(.vertical, 6)
                            }

                            if displayedPlaces.isEmpty {
                                emptySearchState
                            } else {
                                ForEach(displayedPlaces) { place in
                                    PlaceCardView(
                                        place: place,
                                        onTapCard: { selectedPlaceForDetail = place },
                                        onQuickAdd: { selectedPlaceForQuickAdd = place }
                                    )
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 100)
                    }
                }
            }
        }
        .sheet(item: $selectedPlaceForDetail) { place in
            PlaceDetailSheet(
                place: place,
                onAddToTrip: {
                    selectedPlaceForDetail = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        selectedPlaceForQuickAdd = place
                    }
                }
            )
        }
        .sheet(item: $selectedPlaceForQuickAdd) { place in
            AddToItinerarySheet(place: place)
        }
        .sheet(isPresented: $showAIDiscoverSheet) {
            AIDiscoverSheet(initialCity: selectedCity == "All Cities" ? "Da Nang" : selectedCity)
        }
        .fullScreenCover(item: $fullMapExplorerPlace) { place in
            InAppPlaceMapExplorerView(
                place: place,
                onAddToTrip: { selectedPlaceForQuickAdd = place }
            )
        }
    }

    // MARK: - Simplified, Focused Header

    private var cleanHeader: some View {
        VStack(spacing: 10) {
            // Row 1: Title + Simple List/Map Toggle + AI Button
            HStack(spacing: 10) {
                Text("Explore")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(WCTheme.obsidian)

                Spacer()

                // Simple 2-way List / Map Toggle
                HStack(spacing: 3) {
                    ForEach(ExploreViewMode.allCases) { mode in
                        let active = viewMode == mode
                        Button {
                            withAnimation(.snappy) {
                                viewMode = mode
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: mode == .list ? "list.bullet" : "map")
                                    .font(.system(size: 11, weight: .bold))
                                Text(mode.rawValue)
                                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            }
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(
                                Capsule()
                                    .fill(active ? WCTheme.obsidian : Color.clear)
                            )
                            .foregroundStyle(active ? .white : WCTheme.secondaryInk)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(Color.white, in: Capsule())

                Button {
                    showAIDiscoverSheet = true
                } label: {
                    Image(systemName: "sparkles")
                        .font(.system(size: 14, weight: .bold))
                        .frame(width: 36, height: 36)
                        .background(Color.white, in: Circle())
                        .foregroundStyle(WCTheme.obsidian)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)

            // Row 2: Clean Inline Search Bar
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(WCTheme.secondaryInk)

                TextField("Search \(selectedCity == "All Cities" ? "any city" : selectedCity) or live map...", text: $searchText)
                    .font(.subheadline)
                    .submitLabel(.search)
                    .onSubmit {
                        Task {
                            await store.performMapKitSearch(query: searchText, cityHint: selectedCity)
                        }
                    }

                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                        store.liveMapResults = []
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.horizontal, 18)

            // Row 3: Destination City Chips (Da Nang right at front!)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(store.allKnownCities, id: \.self) { city in
                        let active = selectedCity == city
                        Button {
                            withAnimation(.snappy) {
                                selectedCity = city
                                previewedMapPlace = nil
                            }
                        } label: {
                            Text(city)
                                .font(.system(size: 13, weight: active ? .bold : .medium, design: .rounded))
                                .padding(.horizontal, 14)
                                .frame(height: 32)
                                .background(
                                    Capsule()
                                        .fill(active ? WCTheme.obsidian : Color.white)
                                )
                                .foregroundStyle(active ? .white : WCTheme.obsidian)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 18)
            }

            // Row 4: Clean Category Filter Chips
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Button {
                        withAnimation(.snappy) { selectedCategory = nil }
                    } label: {
                        Text("All")
                            .font(.system(size: 12, weight: selectedCategory == nil ? .bold : .medium, design: .rounded))
                            .padding(.horizontal, 13)
                            .frame(height: 29)
                            .background(
                                Capsule()
                                    .fill(selectedCategory == nil ? WCTheme.obsidian.opacity(0.12) : Color.white.opacity(0.75))
                            )
                            .foregroundStyle(WCTheme.obsidian)
                    }
                    .buttonStyle(.plain)

                    ForEach(PlaceCategory.allCases) { cat in
                        let active = selectedCategory == cat
                        Button {
                            withAnimation(.snappy) {
                                selectedCategory = active ? nil : cat
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: cat.icon)
                                    .font(.system(size: 10.5, weight: .semibold))
                                Text(cat.rawValue)
                                    .font(.system(size: 12, weight: active ? .bold : .medium, design: .rounded))
                            }
                            .padding(.horizontal, 11)
                            .frame(height: 29)
                            .background(
                                Capsule()
                                    .fill(active ? cat.accentColor : Color.white.opacity(0.75))
                            )
                            .foregroundStyle(active ? .white : WCTheme.secondaryInk)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 18)
            }
        }
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    // MARK: - Clean In-App Map View

    private var inAppExploreMapView: some View {
        ZStack(alignment: .bottom) {
            Map {
                UserAnnotation()
                ForEach(displayedPlaces) { place in
                    let isSelected = previewedMapPlace?.id == place.id
                    Annotation("", coordinate: place.coordinate) {
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                previewedMapPlace = place
                            }
                        } label: {
                            VStack(spacing: 3) {
                                TravelPhotoView(urlString: place.resolvedPhotoURL, category: place.category)
                                    .frame(width: isSelected ? 64 : 50, height: isSelected ? 64 : 50)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .strokeBorder(isSelected ? WCTheme.obsidian : Color.white, lineWidth: 2.5)
                                    )
                                    .shadow(color: .black.opacity(0.2), radius: 6, y: 3)

                                Text(place.name)
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundStyle(WCTheme.obsidian)
                                    .lineLimit(1)
                                    .frame(maxWidth: 96)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(Color.white.opacity(0.95), in: Capsule())
                                    .shadow(color: .black.opacity(0.1), radius: 2, y: 1)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .mapStyle(
                exploreMapStyle == .standard
                    ? .standard(elevation: .flat, pointsOfInterest: .all)
                    : .hybrid(elevation: .flat, pointsOfInterest: .all)
            )
            .mapControls {
                MapCompass()
                MapUserLocationButton()
            }
            .overlay(alignment: .topLeading) {
                Button {
                    exploreMapStyle = exploreMapStyle == .standard ? .hybrid : .standard
                } label: {
                    Label(
                        exploreMapStyle == .standard ? "Satellite" : "Standard",
                        systemImage: exploreMapStyle == .standard ? "globe.americas.fill" : "map.fill"
                    )
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(Color.white.opacity(0.95), in: Capsule())
                    .foregroundStyle(WCTheme.obsidian)
                    .shadow(color: .black.opacity(0.1), radius: 6, y: 2)
                }
                .buttonStyle(.plain)
                .padding(14)
            }

            if let spot = previewedMapPlace {
                HStack(spacing: 12) {
                    TravelPhotoView(urlString: spot.resolvedPhotoURL, category: spot.category)
                        .frame(width: 62, height: 62)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    VStack(alignment: .leading, spacing: 4) {
                        Text(spot.name)
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(WCTheme.obsidian)
                            .lineLimit(1)
                        Text("★ \(String(format: "%.1f", spot.rating)) · \(spot.neighborhood)")
                            .font(.caption)
                            .foregroundStyle(WCTheme.secondaryInk)
                            .lineLimit(1)

                        HStack(spacing: 8) {
                            Button("Details") {
                                selectedPlaceForDetail = spot
                            }
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(WCTheme.subtlePill, in: Capsule())
                            .foregroundStyle(WCTheme.obsidian)

                            Button("Route & Nearby") {
                                fullMapExplorerPlace = spot
                            }
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(WCTheme.subtlePill, in: Capsule())
                            .foregroundStyle(WCTheme.obsidian)
                        }
                    }

                    Spacer(minLength: 0)

                    Button {
                        selectedPlaceForQuickAdd = spot
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 13, weight: .black))
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(WCTheme.obsidian, in: Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(12)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .shadow(color: .black.opacity(0.14), radius: 14, y: 5)
                .padding(12)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(Color.white, lineWidth: 3)
        )
    }

    private var emptySearchState: some View {
        VStack(spacing: 14) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 36))
                .foregroundStyle(WCTheme.secondaryInk)

            Text("No matching spots")
                .font(.headline)

            if !searchText.isEmpty {
                Button {
                    Task {
                        await store.performMapKitSearch(query: searchText, cityHint: selectedCity)
                    }
                } label: {
                    Text("Search \"\(searchText)\" on Live Map")
                        .font(.subheadline.weight(.bold))
                        .padding(.horizontal, 20)
                        .frame(height: 42)
                        .background(WCTheme.obsidian, in: Capsule())
                        .foregroundStyle(.white)
                }
            } else {
                Button("Show All Places") {
                    selectedCity = "All Cities"
                    selectedCategory = nil
                }
                .buttonStyle(.borderedProminent)
                .tint(WCTheme.obsidian)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - AI Discover Sheet

struct AIDiscoverSheet: View {
    @Environment(TravelStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State var initialCity: String
    @State private var customFocus: String = ""
    @State private var errorMessage: String? = nil

    var body: some View {
        NavigationStack {
            Form {
                Section("Destination & Vibe") {
                    TextField("City (e.g. Da Nang, Hoi An, Hanoi)", text: $initialCity)
                    TextField("Special focus (e.g. beach cafes, local seafood, sunset spots)", text: $customFocus, axis: .vertical)
                        .lineLimit(2...4)
                }

                if !store.hasAPIKey {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("AI API Key Optional", systemImage: "key.fill")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.orange)
                            Text("Add your Gemini or OpenAI API key in the AI & DNA tab to generate custom AI picks for any destination.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Button("Open AI Settings") {
                                dismiss()
                                store.selectedTab = 3
                            }
                            .font(.caption.weight(.bold))
                        }
                        .padding(.vertical, 4)
                    }
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Button {
                        Task {
                            errorMessage = nil
                            do {
                                try await store.generateAIPlaces(city: initialCity, customFocus: customFocus)
                                dismiss()
                            } catch {
                                errorMessage = error.localizedDescription
                            }
                        }
                    } label: {
                        HStack {
                            Spacer()
                            if store.isGeneratingAI {
                                ProgressView().padding(.trailing, 8)
                                Text("Generating...")
                            } else {
                                Image(systemName: "sparkles")
                                Text("Generate Recommendations")
                            }
                            Spacer()
                        }
                        .fontWeight(.bold)
                    }
                    .disabled(store.isGeneratingAI || !store.hasAPIKey || initialCity.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .navigationTitle("AI Picks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}
