import SwiftUI
import MapKit
import CoreLocation

enum InAppTransportMode: String, CaseIterable, Identifiable {
    case walking = "Walk"
    case driving = "Drive"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .walking: return "figure.walk"
        case .driving: return "car.fill"
        }
    }

    var mkType: MKDirectionsTransportType {
        switch self {
        case .walking: return .walking
        case .driving: return .automobile
        }
    }
}

enum InAppMapStyleOption: String, CaseIterable, Identifiable {
    case standard = "3D Map"
    case hybrid = "Satellite"

    var id: String { rawValue }
}

struct RouteLegInfo: Identifiable {
    let id = UUID()
    let fromName: String
    let toName: String
    let distanceMeters: CLLocationDistance
    let expectedTravelTime: TimeInterval
    let polyline: MKPolyline?
    let steps: [RouteStepItem]

    var formattedDistance: String {
        if distanceMeters >= 1000 {
            return String(format: "%.1f km", distanceMeters / 1000.0)
        }
        return "\(Int(distanceMeters)) m"
    }

    var formattedDuration: String {
        let mins = max(1, Int(round(expectedTravelTime / 60.0)))
        if mins >= 60 {
            return "\(mins / 60)h \(mins % 60)m"
        }
        return "\(mins) min"
    }
}

struct RouteStepItem: Identifiable {
    let id = UUID()
    let instructions: String
    let distanceMeters: CLLocationDistance

    var formattedDistance: String {
        if distanceMeters >= 1000 {
            return String(format: "%.1f km", distanceMeters / 1000.0)
        }
        return "\(max(10, Int(distanceMeters))) m"
    }
}

// MARK: - 1. Full In-App Guided Trip & Turn-by-Turn Navigator (Replaces external Apple Maps!)

struct InAppTripNavigatorView: View {
    @Environment(TravelStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let tripID: UUID
    let stops: [ItineraryStop]

    @State private var activeStopIndex: Int = 0
    @State private var transportMode: InAppTransportMode = .walking
    @State private var mapStyleOption: InAppMapStyleOption = .standard
    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var zoomDelta: Double = 0.025

    @State private var routeLegs: [Int: RouteLegInfo] = [:] // key = destination stop index (1..<stops.count)
    @State private var isCalculatingRoutes: Bool = false
    @State private var showTurnByTurnSteps: Bool = false
    @State private var nearbyPOIs: [RecommendedPlace] = []
    @State private var selectedNearbyFilter: String? = nil

    private var currentStop: ItineraryStop? {
        guard stops.indices.contains(activeStopIndex) else { return stops.first }
        return stops[activeStopIndex]
    }

    private var activeLeg: RouteLegInfo? {
        if activeStopIndex > 0, let leg = routeLegs[activeStopIndex] {
            return leg
        }
        if stops.count > 1, let firstLeg = routeLegs[1] {
            return firstLeg
        }
        return nil
    }

    var body: some View {
        ZStack {
            // Full-Screen In-App Interactive Apple Map
            Map(position: $cameraPosition) {
                UserAnnotation()

                // Real street-level MKRoute polylines between consecutive stops
                ForEach(Array(routeLegs.keys.sorted()), id: \.self) { legIdx in
                    if let polyline = routeLegs[legIdx]?.polyline {
                        MapPolyline(polyline)
                            .stroke(
                                legIdx == activeStopIndex || (activeStopIndex == 0 && legIdx == 1)
                                    ? WCTheme.obsidian
                                    : Color.gray.opacity(0.45),
                                style: StrokeStyle(lineWidth: legIdx == activeStopIndex ? 5 : 3.5, lineCap: .round, lineJoin: .round)
                            )
                    }
                }

                // Fallback straight connector if routes haven't loaded yet
                if routeLegs.isEmpty && stops.count > 1 {
                    MapPolyline(coordinates: stops.map(\.place.coordinate))
                        .stroke(WCTheme.obsidian.opacity(0.65), style: StrokeStyle(lineWidth: 3, dash: [6, 4]))
                }

                // Nearby discovered POIs (Transit, Cafes, Convenience, etc.)
                ForEach(nearbyPOIs) { poi in
                    Annotation(poi.name, coordinate: poi.coordinate) {
                        HStack(spacing: 4) {
                            Image(systemName: poi.category.icon)
                                .font(.system(size: 10, weight: .bold))
                            Text(poi.name)
                                .font(.system(size: 10, weight: .bold))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(WCTheme.mintSticker, in: Capsule())
                        .foregroundStyle(WCTheme.obsidian)
                        .shadow(radius: 4)
                    }
                }

                // Numbered Photo Stop Annotations
                ForEach(Array(stops.enumerated()), id: \.element.id) { idx, stop in
                    let isSelected = idx == activeStopIndex
                    Annotation("", coordinate: stop.place.coordinate) {
                        Button {
                            focusOnStop(at: idx)
                        } label: {
                            VStack(spacing: 3) {
                                ZStack(alignment: .topTrailing) {
                                    TravelPhotoView(urlString: stop.place.resolvedPhotoURL, category: stop.place.category)
                                        .frame(width: isSelected ? 60 : 44, height: isSelected ? 60 : 44)
                                        .clipShape(RoundedRectangle(cornerRadius: isSelected ? 15 : 11, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: isSelected ? 15 : 11, style: .continuous)
                                                .strokeBorder(isSelected ? WCTheme.obsidian : Color.white, lineWidth: isSelected ? 3 : 2.5)
                                        )
                                        .shadow(color: .black.opacity(0.22), radius: 8, y: 4)

                                    Text("\(idx + 1)")
                                        .font(.system(size: 10, weight: .black, design: .rounded))
                                        .foregroundStyle(.white)
                                        .frame(width: 20, height: 20)
                                        .background(
                                            stop.isCompleted ? Color.green : WCTheme.obsidian,
                                            in: Circle()
                                        )
                                        .offset(x: 6, y: -6)
                                }

                                Text(stop.place.name)
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(Color.white.opacity(0.95), in: Capsule())
                                    .foregroundStyle(WCTheme.obsidian)
                                    .shadow(color: .black.opacity(0.1), radius: 3, y: 1)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .mapStyle(
                mapStyleOption == .standard
                    ? .standard(elevation: .flat, pointsOfInterest: .all)
                    : .hybrid(elevation: .flat, pointsOfInterest: .all)
            )
            .mapControls {
                MapCompass()
                MapUserLocationButton()
                MapPitchToggle()
            }
            .ignoresSafeArea()

            // Top Floating Controls + Nearby Quick Chips
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Button {
                        dismiss()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 13, weight: .black))
                            Text("Exit Guide")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 40)
                        .background(Color.white, in: Capsule())
                        .foregroundStyle(WCTheme.obsidian)
                        .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    // Walk / Drive Switcher
                    HStack(spacing: 4) {
                        ForEach(InAppTransportMode.allCases) { mode in
                            let active = transportMode == mode
                            Button {
                                transportMode = mode
                                Task { await calculateAllRouteLegs() }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: mode.icon)
                                        .font(.system(size: 11, weight: .bold))
                                    Text(mode.rawValue)
                                        .font(.system(size: 11, weight: .bold, design: .rounded))
                                }
                                .padding(.horizontal, 10)
                                .frame(height: 32)
                                .background(active ? WCTheme.obsidian : Color.clear, in: Capsule())
                                .foregroundStyle(active ? .white : WCTheme.obsidian)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(4)
                    .background(Color.white, in: Capsule())
                    .shadow(color: .black.opacity(0.10), radius: 8, y: 3)

                    // 3D Map / Satellite Toggle
                    Button {
                        mapStyleOption = mapStyleOption == .standard ? .hybrid : .standard
                    } label: {
                        Image(systemName: mapStyleOption == .standard ? "globe.americas.fill" : "map.fill")
                            .font(.system(size: 15, weight: .bold))
                            .frame(width: 40, height: 40)
                            .background(Color.white, in: Circle())
                            .foregroundStyle(WCTheme.obsidian)
                            .shadow(color: .black.opacity(0.10), radius: 8, y: 3)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)

                // In-App Nearby Explorer Chips around Active Stop (No external Maps needed!)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(["Train & Subway", "Coffee", "Restroom / Convenience", "ATM"], id: \.self) { query in
                            let active = selectedNearbyFilter == query
                            Button {
                                toggleNearbySearch(query)
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: active ? "xmark.circle.fill" : "sparkle.magnifyingglass")
                                        .font(.system(size: 11, weight: .bold))
                                    Text("Nearby \(query)")
                                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                }
                                .padding(.horizontal, 12)
                                .frame(height: 32)
                                .background(active ? WCTheme.obsidian : Color.white.opacity(0.95), in: Capsule())
                                .foregroundStyle(active ? .white : WCTheme.obsidian)
                                .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                }

                Spacer()

                // Floating Zoom + Overview Controls on left
                HStack {
                    VStack(spacing: 0) {
                        Button {
                            zoomIn()
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 13, weight: .bold))
                                .frame(width: 36, height: 36)
                        }
                        Divider().frame(width: 20)
                        Button {
                            zoomOut()
                        } label: {
                            Image(systemName: "minus")
                                .font(.system(size: 13, weight: .bold))
                                .frame(width: 36, height: 36)
                        }
                        Divider().frame(width: 20)
                        Button {
                            withAnimation { cameraPosition = .automatic }
                        } label: {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 12, weight: .bold))
                                .frame(width: 36, height: 36)
                        }
                    }
                    .foregroundStyle(WCTheme.obsidian)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: .black.opacity(0.12), radius: 10, y: 4)

                    Spacer()
                }
                .padding(.horizontal, 16)

                // Bottom Interactive Guided Navigation Card (100% In-App!)
                bottomNavigatorDeck
            }
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .onAppear {
            LocationPermissionHelper.shared.requestIfNeeded()
            focusOnStop(at: 0)
            Task {
                await calculateAllRouteLegs()
            }
        }
    }

    // MARK: - Bottom Guided Navigation Card & Turn-by-Turn Drawer

    private var bottomNavigatorDeck: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let stop = currentStop {
                // Stop Header & Stop Switcher Pills
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Array(stops.enumerated()), id: \.element.id) { idx, item in
                            let selected = idx == activeStopIndex
                            Button {
                                focusOnStop(at: idx)
                            } label: {
                                HStack(spacing: 5) {
                                    Text("\(idx + 1)")
                                        .font(.system(size: 10.5, weight: .black, design: .rounded))
                                        .frame(width: 18, height: 18)
                                        .background(
                                            selected ? Color.white : WCTheme.subtlePill,
                                            in: Circle()
                                        )
                                        .foregroundStyle(WCTheme.obsidian)
                                    Text(item.place.name)
                                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                        .lineLimit(1)
                                }
                                .padding(.horizontal, 10)
                                .frame(height: 30)
                                .background(selected ? WCTheme.obsidian : WCTheme.subtlePill, in: Capsule())
                                .foregroundStyle(selected ? .white : WCTheme.obsidian)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Active Stop Details + Live Leg ETA
                HStack(spacing: 12) {
                    TravelPhotoView(urlString: stop.place.resolvedPhotoURL, category: stop.place.category)
                        .frame(width: 64, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text("Day \(stop.dayNumber) · \(stop.startTime)")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(WCTheme.secondaryInk)
                            if isCalculatingRoutes {
                                ProgressView().scaleEffect(0.65)
                            } else if let leg = activeLeg {
                                Text("• \(leg.formattedDuration) (\(leg.formattedDistance))")
                                    .font(.caption2.weight(.heavy))
                                    .foregroundStyle(Color(red: 0.14, green: 0.56, blue: 0.34))
                            }
                        }

                        Text(stop.place.name)
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(WCTheme.obsidian)
                            .lineLimit(1)

                        Text(stop.customNotes.isEmpty ? stop.place.insiderTip : stop.customNotes)
                            .font(.caption)
                            .foregroundStyle(WCTheme.secondaryInk)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 0)
                }

                // Expandable In-App Turn-by-Turn Street Directions
                if showTurnByTurnSteps, let leg = activeLeg, !leg.steps.isEmpty {
                    Divider()
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Route: \(leg.fromName) → \(leg.toName)")
                            .font(.caption.weight(.heavy))
                            .foregroundStyle(WCTheme.obsidian)

                        ScrollView {
                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(Array(leg.steps.enumerated()), id: \.element.id) { sIdx, step in
                                    HStack(alignment: .top, spacing: 8) {
                                        Text("\(sIdx + 1).")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(WCTheme.secondaryInk)
                                            .frame(width: 20, alignment: .leading)
                                        Text(step.instructions)
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(WCTheme.obsidian)
                                        Spacer()
                                        Text(step.formattedDistance)
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(WCTheme.secondaryInk)
                                    }
                                }
                            }
                        }
                        .frame(maxHeight: 135)
                    }
                }

                // Action Buttons Row (Steps Toggle + Check-In / Next Stop)
                HStack(spacing: 10) {
                    if let leg = activeLeg, !leg.steps.isEmpty {
                        Button {
                            withAnimation(.snappy) {
                                showTurnByTurnSteps.toggle()
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "list.bullet.indent")
                                Text(showTurnByTurnSteps ? "Hide Steps" : "Directions (\(leg.steps.count))")
                            }
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .padding(.horizontal, 14)
                            .frame(height: 44)
                            .background(WCTheme.subtlePill, in: Capsule())
                            .foregroundStyle(WCTheme.obsidian)
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        store.toggleStopCompleted(in: tripID, stopID: stop.id)
                        if activeStopIndex + 1 < stops.count {
                            focusOnStop(at: activeStopIndex + 1)
                        }
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: stop.isCompleted ? "checkmark.circle.fill" : "location.fill")
                            Text(activeStopIndex + 1 < stops.count ? "Check In & Next Stop →" : "Complete Final Stop ✓")
                        }
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(WCTheme.obsidian, in: Capsule())
                        .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.16), radius: 22, y: 8)
        )
        .padding(.horizontal, 14)
    }

    // MARK: - Helpers & Native MKDirections Calculation

    private func focusOnStop(at index: Int) {
        guard stops.indices.contains(index) else { return }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.82)) {
            activeStopIndex = index
            zoomDelta = 0.018
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: stops[index].place.coordinate,
                    span: MKCoordinateSpan(latitudeDelta: zoomDelta, longitudeDelta: zoomDelta)
                )
            )
        }
        if let filter = selectedNearbyFilter {
            runNearbySearch(query: filter)
        }
    }

    private func zoomIn() {
        guard let coord = currentStop?.place.coordinate else { return }
        zoomDelta = max(0.003, zoomDelta * 0.55)
        withAnimation {
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: coord,
                    span: MKCoordinateSpan(latitudeDelta: zoomDelta, longitudeDelta: zoomDelta)
                )
            )
        }
    }

    private func zoomOut() {
        guard let coord = currentStop?.place.coordinate else { return }
        zoomDelta = min(0.5, zoomDelta * 1.8)
        withAnimation {
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: coord,
                    span: MKCoordinateSpan(latitudeDelta: zoomDelta, longitudeDelta: zoomDelta)
                )
            )
        }
    }

    private func toggleNearbySearch(_ query: String) {
        if selectedNearbyFilter == query {
            selectedNearbyFilter = nil
            nearbyPOIs = []
        } else {
            selectedNearbyFilter = query
            runNearbySearch(query: query)
        }
    }

    private func runNearbySearch(query: String) {
        guard let center = currentStop?.place.coordinate else { return }
        Task {
            let req = MKLocalSearch.Request()
            req.naturalLanguageQuery = query
            req.region = MKCoordinateRegion(
                center: center,
                span: MKCoordinateSpan(latitudeDelta: 0.015, longitudeDelta: 0.015)
            )
            if let resp = try? await MKLocalSearch(request: req).start() {
                nearbyPOIs = resp.mapItems.prefix(6).compactMap { item in
                    guard let name = item.name else { return nil }
                    return RecommendedPlace(
                        name: name,
                        city: currentStop?.place.city ?? "",
                        neighborhood: item.placemark.thoroughfare ?? "Nearby",
                        category: query.contains("Coffee") ? .cafeShopping : .hiddenGem,
                        rating: 4.6,
                        reviewCount: 120,
                        baseMatchScore: 90,
                        priceLevel: .budget,
                        summary: "Nearby \(query)",
                        insiderTip: "",
                        bestTimeToVisit: "Anytime",
                        suggestedDurationMinutes: 20,
                        tags: [query],
                        latitude: item.placemark.coordinate.latitude,
                        longitude: item.placemark.coordinate.longitude,
                        source: .mapKit
                    )
                }
            }
        }
    }

    private func calculateAllRouteLegs() async {
        guard stops.count > 1 else { return }
        isCalculatingRoutes = true
        defer { isCalculatingRoutes = false }

        var newLegs: [Int: RouteLegInfo] = [:]
        for idx in 1..<stops.count {
            let fromPlace = stops[idx - 1].place
            let toPlace = stops[idx].place

            let req = MKDirections.Request()
            req.source = MKMapItem(placemark: MKPlacemark(coordinate: fromPlace.coordinate))
            req.destination = MKMapItem(placemark: MKPlacemark(coordinate: toPlace.coordinate))
            req.transportType = transportMode.mkType

            if let response = try? await MKDirections(request: req).calculate(),
               let primary = response.routes.first {
                let stepItems = primary.steps
                    .filter { !$0.instructions.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                    .map { RouteStepItem(instructions: $0.instructions, distanceMeters: $0.distance) }

                newLegs[idx] = RouteLegInfo(
                    fromName: fromPlace.name,
                    toName: toPlace.name,
                    distanceMeters: primary.distance,
                    expectedTravelTime: primary.expectedTravelTime,
                    polyline: primary.polyline,
                    steps: stepItems
                )
            } else {
                // Offline geographic distance estimate fallback
                let locA = CLLocation(latitude: fromPlace.latitude, longitude: fromPlace.longitude)
                let locB = CLLocation(latitude: toPlace.latitude, longitude: toPlace.longitude)
                let dist = locA.distance(from: locB)
                let speed = transportMode == .walking ? 75.0 : 450.0 // meters per min
                newLegs[idx] = RouteLegInfo(
                    fromName: fromPlace.name,
                    toName: toPlace.name,
                    distanceMeters: dist,
                    expectedTravelTime: (dist / speed) * 60.0,
                    polyline: nil,
                    steps: []
                )
            }
        }
        routeLegs = newLegs
    }
}

// MARK: - 2. Single-Spot In-App Full Map & Nearby Explorer (For PlaceDetailSheet!)

struct InAppPlaceMapExplorerView: View {
    @Environment(\.dismiss) private var dismiss
    let place: RecommendedPlace
    let onAddToTrip: () -> Void

    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var mapStyleOption: InAppMapStyleOption = .standard
    @State private var zoomDelta: Double = 0.012
    @State private var nearbySpots: [RecommendedPlace] = []
    @State private var activeNearbyCategory: String? = nil
    @State private var routeFromUser: RouteLegInfo? = nil
    @State private var showSteps: Bool = false

    var body: some View {
        ZStack {
            Map(position: $cameraPosition) {
                UserAnnotation()

                if let polyline = routeFromUser?.polyline {
                    MapPolyline(polyline)
                        .stroke(WCTheme.obsidian, style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                }

                ForEach(nearbySpots) { item in
                    Annotation(item.name, coordinate: item.coordinate) {
                        HStack(spacing: 4) {
                            Image(systemName: item.category.icon)
                                .font(.system(size: 10, weight: .bold))
                            Text(item.name)
                                .font(.system(size: 10, weight: .bold))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(WCTheme.mintSticker, in: Capsule())
                        .foregroundStyle(WCTheme.obsidian)
                        .shadow(radius: 4)
                    }
                }

                Annotation("", coordinate: place.coordinate) {
                    VStack(spacing: 4) {
                        TravelPhotoView(urlString: place.resolvedPhotoURL, category: place.category)
                            .frame(width: 62, height: 62)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(Color.white, lineWidth: 3)
                            )
                            .shadow(color: .black.opacity(0.25), radius: 8, y: 4)

                        Text(place.name)
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(WCTheme.obsidian, in: Capsule())
                            .foregroundStyle(.white)
                    }
                }
            }
            .mapStyle(
                mapStyleOption == .standard
                    ? .standard(elevation: .flat, pointsOfInterest: .all)
                    : .hybrid(elevation: .flat, pointsOfInterest: .all)
            )
            .mapControls {
                MapCompass()
                MapUserLocationButton()
                MapPitchToggle()
            }
            .ignoresSafeArea()

            VStack(spacing: 10) {
                // Top Bar
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Label("Back", systemImage: "chevron.left")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .padding(.horizontal, 14)
                            .frame(height: 40)
                            .background(Color.white, in: Capsule())
                            .foregroundStyle(WCTheme.obsidian)
                            .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button {
                        calculateRouteFromMyLocation()
                    } label: {
                        Label("Route From Me", systemImage: "location.north.line.fill")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .padding(.horizontal, 13)
                            .frame(height: 40)
                            .background(Color.white, in: Capsule())
                            .foregroundStyle(WCTheme.obsidian)
                            .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
                    }
                    .buttonStyle(.plain)

                    Button {
                        mapStyleOption = mapStyleOption == .standard ? .hybrid : .standard
                    } label: {
                        Image(systemName: mapStyleOption == .standard ? "globe.americas.fill" : "map.fill")
                            .font(.system(size: 15, weight: .bold))
                            .frame(width: 40, height: 40)
                            .background(Color.white, in: Circle())
                            .foregroundStyle(WCTheme.obsidian)
                            .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)

                // Explore Nearby Chips (100% in-app!)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(["Transit Station", "Cafe", "Restaurant", "Photo Spot"], id: \.self) { tag in
                            let active = activeNearbyCategory == tag
                            Button {
                                if active {
                                    activeNearbyCategory = nil
                                    nearbySpots = []
                                } else {
                                    activeNearbyCategory = tag
                                    searchAroundPlace(query: tag)
                                }
                            } label: {
                                Text(active ? "✕ Nearby \(tag)" : "Nearby \(tag)")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 12)
                                    .frame(height: 32)
                                    .background(active ? WCTheme.obsidian : Color.white.opacity(0.95), in: Capsule())
                                    .foregroundStyle(active ? .white : WCTheme.obsidian)
                                    .shadow(color: .black.opacity(0.08), radius: 5, y: 2)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                }

                Spacer()

                // Zoom Controls
                HStack {
                    VStack(spacing: 0) {
                        Button {
                            zoomDelta = max(0.002, zoomDelta * 0.55)
                            updateCamera()
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 13, weight: .bold))
                                .frame(width: 36, height: 36)
                        }
                        Divider().frame(width: 20)
                        Button {
                            zoomDelta = min(0.25, zoomDelta * 1.8)
                            updateCamera()
                        } label: {
                            Image(systemName: "minus")
                                .font(.system(size: 13, weight: .bold))
                                .frame(width: 36, height: 36)
                        }
                    }
                    .foregroundStyle(WCTheme.obsidian)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: .black.opacity(0.12), radius: 8, y: 3)

                    Spacer()
                }
                .padding(.horizontal, 16)

                // Bottom Spot Summary & In-App Directions Card
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        TravelPhotoView(urlString: place.resolvedPhotoURL, category: place.category)
                            .frame(width: 58, height: 58)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                        VStack(alignment: .leading, spacing: 3) {
                            Text(place.name)
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .foregroundStyle(WCTheme.obsidian)
                            Text("\(place.neighborhood), \(place.city) · ★ \(String(format: "%.1f", place.rating))")
                                .font(.caption)
                                .foregroundStyle(WCTheme.secondaryInk)
                            if let leg = routeFromUser {
                                Text("Live Route: \(leg.formattedDuration) · \(leg.formattedDistance)")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(Color(red: 0.14, green: 0.56, blue: 0.34))
                            }
                        }
                        Spacer()
                    }

                    if showSteps, let leg = routeFromUser, !leg.steps.isEmpty {
                        Divider()
                        ScrollView {
                            VStack(alignment: .leading, spacing: 6) {
                                ForEach(Array(leg.steps.enumerated()), id: \.element.id) { i, step in
                                    HStack {
                                        Text("\(i + 1). \(step.instructions)")
                                            .font(.caption)
                                            .foregroundStyle(WCTheme.obsidian)
                                        Spacer()
                                        Text(step.formattedDistance)
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(WCTheme.secondaryInk)
                                    }
                                }
                            }
                        }
                        .frame(maxHeight: 110)
                    }

                    HStack(spacing: 10) {
                        if let leg = routeFromUser, !leg.steps.isEmpty {
                            Button {
                                withAnimation { showSteps.toggle() }
                            } label: {
                                Text(showSteps ? "Hide Steps" : "Steps (\(leg.steps.count))")
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 14)
                                    .frame(height: 44)
                                    .background(WCTheme.subtlePill, in: Capsule())
                                    .foregroundStyle(WCTheme.obsidian)
                            }
                            .buttonStyle(.plain)
                        }

                        Button {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                                onAddToTrip()
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "calendar.badge.plus")
                                Text("Add to Itinerary")
                            }
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(WCTheme.obsidian, in: Capsule())
                            .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .shadow(color: .black.opacity(0.15), radius: 18, y: 6)
                .padding(.horizontal, 14)
            }
            .padding(.vertical, 10)
        }
        .onAppear {
            LocationPermissionHelper.shared.requestIfNeeded()
            updateCamera()
        }
    }

    private func updateCamera() {
        withAnimation {
            cameraPosition = .region(
                MKCoordinateRegion(
                    center: place.coordinate,
                    span: MKCoordinateSpan(latitudeDelta: zoomDelta, longitudeDelta: zoomDelta)
                )
            )
        }
    }

    private func searchAroundPlace(query: String) {
        Task {
            let req = MKLocalSearch.Request()
            req.naturalLanguageQuery = query
            req.region = MKCoordinateRegion(
                center: place.coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.015, longitudeDelta: 0.015)
            )
            if let resp = try? await MKLocalSearch(request: req).start() {
                nearbySpots = resp.mapItems.prefix(6).compactMap { item in
                    guard let name = item.name else { return nil }
                    return RecommendedPlace(
                        name: name,
                        city: place.city,
                        neighborhood: item.placemark.thoroughfare ?? "Nearby",
                        category: query == "Cafe" ? .cafeShopping : (query == "Restaurant" ? .food : .photoSpot),
                        rating: 4.6,
                        reviewCount: 100,
                        baseMatchScore: 90,
                        priceLevel: .moderate,
                        summary: "Nearby \(query)",
                        insiderTip: "",
                        bestTimeToVisit: "Anytime",
                        suggestedDurationMinutes: 30,
                        tags: [query],
                        latitude: item.placemark.coordinate.latitude,
                        longitude: item.placemark.coordinate.longitude,
                        source: .mapKit
                    )
                }
            }
        }
    }

    private func calculateRouteFromMyLocation() {
        Task {
            let req = MKDirections.Request()
            req.source = MKMapItem.forCurrentLocation()
            req.destination = MKMapItem(placemark: MKPlacemark(coordinate: place.coordinate))
            req.transportType = .automobile

            if let resp = try? await MKDirections(request: req).calculate(),
               let route = resp.routes.first {
                let steps = route.steps
                    .filter { !$0.instructions.isEmpty }
                    .map { RouteStepItem(instructions: $0.instructions, distanceMeters: $0.distance) }
                routeFromUser = RouteLegInfo(
                    fromName: "Current Location",
                    toName: place.name,
                    distanceMeters: route.distance,
                    expectedTravelTime: route.expectedTravelTime,
                    polyline: route.polyline,
                    steps: steps
                )
                withAnimation { cameraPosition = .automatic }
            }
        }
    }
}
