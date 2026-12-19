import SwiftUI
import MapKit

struct LegDirectionsSheetItem: Identifiable {
    let id = UUID()
    let fromPlace: RecommendedPlace? // nil = from user's current GPS location!
    let toPlace: RecommendedPlace
}

struct TripDetailView: View {
    @Environment(TravelStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let tripID: UUID

    // 0 = Overview (all days), 1...N = specific Day tab
    @State private var selectedTabDay: Int = 1
    @State private var isMapExpanded: Bool = false
    @State private var streetPolylines: [MKPolyline] = []
    @State private var mapCameraPosition: MapCameraPosition = .automatic
    @State private var focusedStopID: UUID? = nil

    @State private var editingStop: ItineraryStop? = nil
    @State private var showDumpPlacesSheet: Bool = false
    @State private var activeLegDirections: LegDirectionsSheetItem? = nil
    @State private var activeFriendsSheetSection: FriendsSheetSection? = nil

    // Signature sky-blue route & pin color (#1BA8FF)
    private let routeSkyBlue = Color(red: 0.11, green: 0.66, blue: 1.0)
    // Signature warm peach/orange Optimize Trip button palette
    private let optimizeOrangeText = Color(red: 0.91, green: 0.45, blue: 0.12)
    private let optimizePeachBg = Color(red: 1.0, green: 0.945, blue: 0.89)

    private var trip: Trip? {
        store.trips.first { $0.id == tripID }
    }

    var body: some View {
        Group {
            if let trip {
                let visibleStops = currentVisibleStops(for: trip)
                let mapStops = visibleStops.filter { $0.place.source != .flight }

                ZStack(alignment: .top) {
                    WCTheme.canvas.ignoresSafeArea()

                    VStack(spacing: 0) {
                        // 1. Unified Interactive Map right inside the Trip Page (Expandable anytime, shows live GPS dot!)
                        ZStack(alignment: .top) {
                            Map(position: $mapCameraPosition) {
                                UserAnnotation()

                                if !streetPolylines.isEmpty {
                                    ForEach(Array(streetPolylines.enumerated()), id: \.offset) { _, poly in
                                        MapPolyline(poly)
                                            .stroke(
                                                routeSkyBlue,
                                                style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round)
                                            )
                                    }
                                } else if mapStops.count > 1 {
                                    MapPolyline(coordinates: mapStops.map(\.place.coordinate))
                                        .stroke(
                                            routeSkyBlue,
                                            style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round)
                                        )
                                }

                                ForEach(Array(mapStops.enumerated()), id: \.element.id) { idx, stop in
                                    let isFocused = focusedStopID == stop.id
                                    Annotation("", coordinate: stop.place.coordinate) {
                                        Button {
                                            focusMapOnStop(stop)
                                        } label: {
                                            VStack(spacing: 3) {
                                                ZStack {
                                                    Circle()
                                                        .fill(isFocused ? WCTheme.obsidian : routeSkyBlue)
                                                        .frame(width: isFocused ? 38 : 32, height: isFocused ? 38 : 32)
                                                        .overlay(
                                                            Circle()
                                                                .strokeBorder(Color.white, lineWidth: 3)
                                                        )
                                                        .shadow(color: routeSkyBlue.opacity(0.38), radius: 6, y: 3)

                                                    Text("\(idx + 1)")
                                                        .font(.system(size: 13.5, weight: .black, design: .rounded))
                                                        .foregroundStyle(.white)
                                                }

                                                if isFocused || isMapExpanded {
                                                    Text(stop.place.name)
                                                        .font(.system(size: 10, weight: .bold, design: .rounded))
                                                        .padding(.horizontal, 7)
                                                        .padding(.vertical, 2.5)
                                                        .background(Color.white.opacity(0.95), in: Capsule())
                                                        .foregroundStyle(WCTheme.obsidian)
                                                        .shadow(color: .black.opacity(0.1), radius: 2, y: 1)
                                                }
                                            }
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                            .mapStyle(.standard(elevation: .flat, pointsOfInterest: .all))
                            .mapControls {
                                MapUserLocationButton()
                                MapCompass()
                            }
                            .frame(height: isMapExpanded ? 410 : 235)
                            .animation(.spring(response: 0.35, dampingFraction: 0.84), value: isMapExpanded)

                            topMapBar(trip: trip)
                                .padding(.horizontal, 16)
                                .padding(.top, 8)
                        }
                        .overlay(alignment: .bottomTrailing) {
                            // Expand / Fit All Map Controls right above the sheet edge
                            HStack(spacing: 8) {
                                if focusedStopID != nil {
                                    Button {
                                        focusedStopID = nil
                                        withAnimation { mapCameraPosition = .automatic }
                                    } label: {
                                        Text("Show Full Day")
                                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                            .padding(.horizontal, 11)
                                            .frame(height: 32)
                                            .background(Color.white.opacity(0.95), in: Capsule())
                                            .foregroundStyle(WCTheme.obsidian)
                                            .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
                                    }
                                    .buttonStyle(.plain)
                                }

                                Button {
                                    isMapExpanded.toggle()
                                } label: {
                                    Image(systemName: isMapExpanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(WCTheme.obsidian)
                                        .frame(width: 32, height: 32)
                                        .background(Color.white.opacity(0.95), in: Circle())
                                        .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.trailing, 16)
                            .padding(.bottom, 28)
                        }

                        // 2. White Rounded Itinerary Sheet Container (Everything in ONE calm screen!)
                        VStack(spacing: 0) {
                            // Tap handle to toggle map size too
                            Button {
                                isMapExpanded.toggle()
                            } label: {
                                Capsule()
                                    .fill(Color.black.opacity(0.16))
                                    .frame(width: 38, height: 4.5)
                                    .padding(.top, 10)
                                    .padding(.bottom, 8)
                                    .frame(maxWidth: .infinity)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            // Underlined Overview | Day 1 | Day 2 | Day 3 Tab Strip
                            underlinedDayTabBar(trip: trip)

                            Divider()

                            ScrollView(showsIndicators: false) {
                                VStack(alignment: .leading, spacing: 14) {
                                    companionsAndSplitQuickBar(trip: trip)
                                        .padding(.top, 12)

                                    dayHeaderWithOptimizeButton(trip: trip)

                                    if visibleStops.isEmpty {
                                        emptyDayPrompt(trip: trip)
                                    } else if selectedTabDay == 0 {
                                        overviewAllDaysSection(trip: trip)
                                    } else {
                                        singleDayFunlidayTimeline(trip: trip, dayStops: visibleStops)
                                    }

                                    // Clean inline "+ Add / Dump More Places" button at bottom of schedule
                                    Button {
                                        showDumpPlacesSheet = true
                                    } label: {
                                        HStack(spacing: 7) {
                                            Image(systemName: "plus.circle.fill")
                                            Text("Add or Dump More Places")
                                        }
                                        .font(.system(size: 14, weight: .bold, design: .rounded))
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 46)
                                        .background(WCTheme.subtlePill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                        .foregroundStyle(WCTheme.obsidian)
                                    }
                                    .buttonStyle(.plain)
                                    .padding(.top, 4)
                                }
                                .padding(.horizontal, 18)
                                .padding(.bottom, 105)
                            }
                        }
                        .background(
                            UnevenRoundedRectangle(
                                topLeadingRadius: 28,
                                bottomLeadingRadius: 0,
                                bottomTrailingRadius: 0,
                                topTrailingRadius: 28,
                                style: .continuous
                            )
                            .fill(Color.white)
                            .shadow(color: .black.opacity(0.08), radius: 18, y: -4)
                        )
                        .offset(y: -18)
                        .padding(.bottom, -18)
                    }
                }
                .toolbar(.hidden, for: .navigationBar)
                .task(id: "\(trip.id)-\(selectedTabDay)-\(trip.stops.count)") {
                    focusedStopID = nil
                    await refreshMapStreetPolylines(for: mapStops)
                    if selectedTabDay > 0 {
                        let dayStops = trip.stops(forDay: selectedTabDay)
                        if dayStops.contains(where: { $0.place.source != .flight && $0.endTime == nil }) {
                            await store.refreshDayTimings(in: trip.id, day: selectedTabDay)
                        }
                    }
                }
                .sheet(item: $editingStop) { stop in
                    EditStopSheet(trip: trip, stop: stop)
                }
                .sheet(isPresented: $showDumpPlacesSheet) {
                    DumpPlacesBatchSheet(
                        trip: trip,
                        defaultDay: selectedTabDay == 0 ? 1 : selectedTabDay
                    )
                }
                .sheet(item: $activeLegDirections) { item in
                    OnDemandLegRouteSheet(item: item)
                }
                .sheet(item: $activeFriendsSheetSection) { section in
                    TripFriendsAndSplitSheet(tripID: trip.id, activeSection: section)
                }
                .onAppear {
                    applyWidgetDeepLinkFocusIfNeeded(for: trip)
                }
                .onChange(of: store.pendingWidgetFocusStopID) { _, _ in
                    applyWidgetDeepLinkFocusIfNeeded(for: trip)
                }
                .task(id: "\(trip.id)-\(trip.isCloudShared)") {
                    guard trip.isCloudShared else { return }
                    while !Task.isCancelled {
                        await store.syncSharedTripNow(trip.id, silent: true)
                        try? await Task.sleep(for: .seconds(6))
                    }
                }
            } else {
                ContentUnavailableView("Trip Not Found", systemImage: "exclamationmark.triangle")
            }
        }
    }

    private func currentVisibleStops(for trip: Trip) -> [ItineraryStop] {
        if selectedTabDay == 0 {
            return trip.stops.sorted { $0.dayNumber < $1.dayNumber }
        }
        return trip.stops(forDay: selectedTabDay)
    }

    private func focusMapOnStop(_ stop: ItineraryStop) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
            focusedStopID = stop.id
            mapCameraPosition = .region(
                MKCoordinateRegion(
                    center: stop.place.coordinate,
                    span: MKCoordinateSpan(latitudeDelta: 0.012, longitudeDelta: 0.012)
                )
            )
        }
    }

    private func applyWidgetDeepLinkFocusIfNeeded(for trip: Trip) {
        if let targetDay = store.pendingWidgetFocusDay {
            selectedTabDay = max(1, min(trip.totalDays, targetDay))
            store.pendingWidgetFocusDay = nil
        }
        if let targetStopID = store.pendingWidgetFocusStopID {
            store.pendingWidgetFocusStopID = nil
            if let match = trip.stops.first(where: { $0.id == targetStopID }) {
                focusMapOnStop(match)
            }
        }
    }

    // MARK: - Top Map Header Bar

    private func topMapBar(trip: Trip) -> some View {
        HStack(spacing: 10) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(WCTheme.obsidian)
                    .frame(width: 38, height: 38)
                    .background(Color.white.opacity(0.95), in: Circle())
                    .shadow(color: .black.opacity(0.10), radius: 6, y: 2)
            }
            .buttonStyle(.plain)

            Text(trip.title)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(WCTheme.obsidian)
                .lineLimit(1)
                .padding(.horizontal, 14)
                .frame(height: 38)
                .background(Color.white.opacity(0.95), in: Capsule())
                .shadow(color: .black.opacity(0.08), radius: 6, y: 2)

            Spacer()

            Button {
                activeFriendsSheetSection = .buddies
            } label: {
                HStack(spacing: 5) {
                    if trip.buddies.count > 1 {
                        OverlappingBuddyStack(buddies: trip.buddies, size: 22, maxVisible: 2)
                    } else {
                        Image(systemName: "person.badge.plus")
                            .font(.system(size: 12.5, weight: .bold))
                    }
                    Text(trip.buddies.count > 1 ? "\(trip.buddies.count)" : "Friends")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                }
                .padding(.horizontal, 11)
                .frame(height: 38)
                .background(Color.white.opacity(0.95), in: Capsule())
                .foregroundStyle(WCTheme.obsidian)
                .shadow(color: .black.opacity(0.10), radius: 6, y: 2)
            }
            .buttonStyle(.plain)

            Button {
                showDumpPlacesSheet = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .black))
                    Text("Places")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                }
                .padding(.horizontal, 12)
                .frame(height: 38)
                .background(Color.white.opacity(0.95), in: Capsule())
                .foregroundStyle(WCTheme.obsidian)
                .shadow(color: .black.opacity(0.10), radius: 6, y: 2)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Underlined Overview | Day 1 | Day 2 | Day 3 Tab Bar

    private func underlinedDayTabBar(trip: Trip) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 22) {
                underlinedTabItem(title: "Overview", dayValue: 0)

                ForEach(1...max(1, trip.totalDays), id: \.self) { day in
                    underlinedTabItem(title: "Day \(day)", dayValue: day)
                }

                Button {
                    store.addDay(to: trip.id)
                    selectedTabDay = trip.totalDays + 1
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .bold))
                        Text("Day")
                            .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(routeSkyBlue)
                    .padding(.bottom, 10)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
        }
    }

    private func underlinedTabItem(title: String, dayValue: Int) -> some View {
        let active = selectedTabDay == dayValue
        return Button {
            withAnimation(.snappy) {
                selectedTabDay = dayValue
            }
        } label: {
            VStack(spacing: 7) {
                Text(title)
                    .font(.system(size: 14.5, weight: active ? .bold : .medium, design: .rounded))
                    .foregroundStyle(active ? WCTheme.obsidian : WCTheme.secondaryInk)

                Capsule()
                    .fill(active ? routeSkyBlue : Color.clear)
                    .frame(height: 3)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Friends Co-Editing & Per-Person Split Quick Bar

    private func companionsAndSplitQuickBar(trip: Trip) -> some View {
        let perPersonAmount = trip.totalLoggedExpenses > 0
            ? trip.perPersonLoggedExpense
            : trip.perPersonEstimatedBudget
        let prefix = trip.totalLoggedExpenses > 0 ? "" : "~"

        return HStack(spacing: 8) {
            Button {
                activeFriendsSheetSection = .buddies
            } label: {
                HStack(spacing: 7) {
                    if !trip.buddies.isEmpty {
                        OverlappingBuddyStack(buddies: trip.buddies, size: 24, maxVisible: 3)
                    } else {
                        Image(systemName: "person.2.badge.plus.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(routeSkyBlue)
                    }

                    Text(trip.buddies.count > 1
                         ? "\(trip.buddies.count) Buddies · Invite"
                         : "+ Invite Friends")
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundStyle(WCTheme.obsidian)
                        .lineLimit(1)

                    if trip.isCloudShared {
                        Circle()
                            .fill(WCTheme.mintSticker)
                            .frame(width: 7, height: 7)
                    }
                }
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(WCTheme.subtlePill, in: Capsule())
            }
            .buttonStyle(.plain)

            Spacer(minLength: 4)

            Button {
                activeFriendsSheetSection = .split
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "dollarsign.arrow.circlepath")
                        .font(.system(size: 11.5, weight: .bold))
                        .foregroundStyle(Color(red: 0.14, green: 0.62, blue: 0.36))
                    Text("Split · \(prefix)\(trip.currencySymbol)\(Int(round(perPersonAmount)))/ea")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(WCTheme.obsidian)
                        .lineLimit(1)
                }
                .padding(.horizontal, 11)
                .frame(height: 36)
                .background(WCTheme.subtlePill, in: Capsule())
            }
            .buttonStyle(.plain)

            let pinned = store.isPinnedToWidget(trip.id)
            Button {
                store.pinTripToWidget(trip.id)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: pinned ? "apps.iphone" : "rectangle.on.rectangle")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(pinned ? .white : WCTheme.obsidian)
                    Text(pinned ? "Widget ✓" : "Widget")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundStyle(pinned ? .white : WCTheme.obsidian)
                        .lineLimit(1)
                }
                .padding(.horizontal, 10)
                .frame(height: 36)
                .background(pinned ? WCTheme.obsidian : WCTheme.subtlePill, in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Day Header + Signature Peach/Orange "✨ Optimize Trip" Pill

    private func dayHeaderWithOptimizeButton(trip: Trip) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                if selectedTabDay == 0 {
                    Text("Trip Overview")
                        .font(.system(size: 23, weight: .bold, design: .rounded))
                        .foregroundStyle(WCTheme.obsidian)
                    Text("\(trip.stops.filter { $0.place.source != .flight }.count) spots across \(trip.totalDays) days")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(WCTheme.secondaryInk)
                } else {
                    Text("Day \(selectedTabDay)")
                        .font(.system(size: 23, weight: .bold, design: .rounded))
                        .foregroundStyle(WCTheme.obsidian)
                    Text(trip.formattedDate(forDay: selectedTabDay))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(WCTheme.secondaryInk)
                }
            }

            Spacer()

            Menu {
                if selectedTabDay > 0 {
                    Button {
                        Task {
                            await store.optimizeDayRouteAsync(in: trip.id, day: selectedTabDay)
                            let updatedStops = store.trips.first(where: { $0.id == trip.id })?
                                .stops(forDay: selectedTabDay)
                                .filter { $0.place.source != .flight } ?? []
                            await refreshMapStreetPolylines(for: updatedStops)
                        }
                    } label: {
                        Label("Optimize Day \(selectedTabDay) Route & Stay Times", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                    }
                }

                Button {
                    Task {
                        await store.optimizeWholeTripAsync(in: trip.id)
                        let updatedStops = currentVisibleStops(for: store.trips.first(where: { $0.id == trip.id }) ?? trip)
                            .filter { $0.place.source != .flight }
                        await refreshMapStreetPolylines(for: updatedStops)
                    }
                } label: {
                    Label("Auto-Cluster & Optimize All \(trip.totalDays) Days", systemImage: "sparkles")
                }
            } label: {
                HStack(spacing: 7) {
                    if store.isOptimizingRoute {
                        ProgressView()
                            .tint(optimizeOrangeText)
                            .scaleEffect(0.8)
                    } else {
                        Image(systemName: "sparkles")
                            .font(.system(size: 14.5, weight: .bold))
                    }
                    Text(selectedTabDay == 0 ? "Optimize All" : "Optimize Trip")
                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                }
                .foregroundStyle(optimizeOrangeText)
                .padding(.horizontal, 16)
                .frame(height: 44)
                .background(
                    Capsule()
                        .fill(optimizePeachBg)
                        .shadow(color: optimizeOrangeText.opacity(0.16), radius: 10, y: 4)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(optimizeOrangeText.opacity(0.18), lineWidth: 1)
                )
            } primaryAction: {
                Task {
                    if selectedTabDay == 0 {
                        await store.optimizeWholeTripAsync(in: trip.id)
                    } else {
                        await store.optimizeDayRouteAsync(in: trip.id, day: selectedTabDay)
                    }
                    if let refreshedTrip = store.trips.first(where: { $0.id == trip.id }) {
                        let mStops = currentVisibleStops(for: refreshedTrip).filter { $0.place.source != .flight }
                        await refreshMapStreetPolylines(for: mStops)
                    }
                }
            }
            .disabled(store.isOptimizingRoute)
        }
    }

    // MARK: - Funliday Single-Day Timeline (On-Demand Map Focus, Stay Duration Stepper, & Tappable Transit Legs!)

    private func singleDayFunlidayTimeline(trip: Trip, dayStops: [ItineraryStop]) -> some View {
        let nonFlightIndices = dayStops.indices.filter { dayStops[$0].place.source != .flight }

        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(dayStops.enumerated()), id: \.element.id) { rawIndex, stop in
                if stop.place.source == .flight {
                    FlightMilestoneBannerCard(
                        stop: stop,
                        isArrival: rawIndex == 0
                    )
                    .padding(.vertical, 6)
                } else {
                    let posInVisitable = nonFlightIndices.firstIndex(of: rawIndex) ?? 0
                    let orderNumber = posInVisitable + 1
                    let nextVisitableStop: ItineraryStop? = (posInVisitable + 1 < nonFlightIndices.count)
                        ? dayStops[nonFlightIndices[posInVisitable + 1]]
                        : nil

                    FunlidayStopTimelineCard(
                        orderNumber: orderNumber,
                        stop: stop,
                        isFocusedOnMap: focusedStopID == stop.id,
                        routeSkyBlue: routeSkyBlue,
                        onTapFocusMap: { focusMapOnStop(stop) },
                        onTapDirectionsFromMe: {
                            activeLegDirections = LegDirectionsSheetItem(fromPlace: nil, toPlace: stop.place)
                        },
                        onToggleCompleted: {
                            store.toggleStopCompleted(in: trip.id, stopID: stop.id)
                        },
                        onTapEdit: { editingStop = stop },
                        onAdjustStay: { delta in
                            store.adjustStopStayDuration(in: trip.id, stopID: stop.id, deltaMinutes: delta)
                        }
                    )

                    // Tappable Transit Leg Connector (Tap anytime to inspect how to get from Stop A → Stop B!)
                    if let mins = stop.travelMinutesToNext, let nextStop = nextVisitableStop {
                        HStack(spacing: 10) {
                            Rectangle()
                                .fill(routeSkyBlue.opacity(0.35))
                                .frame(width: 2.5, height: 36)
                                .padding(.leading, 14)

                            Button {
                                activeLegDirections = LegDirectionsSheetItem(
                                    fromPlace: stop.place,
                                    toPlace: nextStop.place
                                )
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: mins <= 12 && (stop.travelDistanceKmToNext ?? 1) < 1.1 ? "figure.walk" : "car.fill")
                                        .font(.system(size: 10.5, weight: .bold))
                                        .foregroundStyle(routeSkyBlue)
                                    if let km = stop.travelDistanceKmToNext {
                                        Text(String(format: "%d min · %.1f km", mins, km))
                                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                            .foregroundStyle(WCTheme.obsidian.opacity(0.75))
                                    } else {
                                        Text("\(mins) min")
                                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                            .foregroundStyle(WCTheme.obsidian.opacity(0.75))
                                    }
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(WCTheme.secondaryInk)
                                }
                                .padding(.horizontal, 11)
                                .padding(.vertical, 5)
                                .background(WCTheme.subtlePill, in: Capsule())
                            }
                            .buttonStyle(.plain)

                            Spacer()
                        }
                    }
                }
            }
        }
    }

    // MARK: - Overview All Days Summary

    private func overviewAllDaysSection(trip: Trip) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(1...max(1, trip.totalDays), id: \.self) { day in
                let dStops = trip.stops(forDay: day)
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Day \(day) · \(trip.formattedDate(forDay: day))")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(WCTheme.obsidian)
                        Spacer()
                        Button("View Day \(day) →") {
                            withAnimation(.snappy) { selectedTabDay = day }
                        }
                        .font(.caption.weight(.bold))
                        .foregroundStyle(routeSkyBlue)
                    }

                    if dStops.isEmpty {
                        Text("No places assigned yet — add places & tap Optimize All.")
                            .font(.caption)
                            .foregroundStyle(WCTheme.secondaryInk)
                    } else {
                        ForEach(Array(dStops.filter { $0.place.source != .flight }.enumerated()), id: \.element.id) { idx, stop in
                            HStack(spacing: 10) {
                                Text("\(idx + 1).")
                                    .font(.system(size: 13, weight: .black, design: .rounded))
                                    .foregroundStyle(routeSkyBlue)
                                    .frame(width: 22, alignment: .leading)

                                TravelPhotoView(urlString: stop.place.resolvedPhotoURL, category: stop.place.category)
                                    .frame(width: 44, height: 44)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(stop.place.name)
                                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                                        .foregroundStyle(WCTheme.obsidian)
                                        .lineLimit(1)
                                    Text("\(stop.formattedTimeWindow) · Stay \(stop.formattedStayDuration)")
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundStyle(WCTheme.secondaryInk)
                                }
                                Spacer()
                            }
                            .padding(10)
                            .background(WCTheme.subtlePill.opacity(0.65), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .onTapGesture {
                                selectedTabDay = day
                                focusMapOnStop(stop)
                            }
                        }
                    }
                }
            }
        }
    }

    private func emptyDayPrompt(trip: Trip) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "mappin.and.ellipse")
                .font(.largeTitle)
                .foregroundStyle(routeSkyBlue)
            Text("Throw in all the places you want to visit!")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(WCTheme.obsidian)
            Text("Dump your wishlist spots into \(trip.destinationCity), then tap 'Optimize Trip' to auto-sort the smoothest route & stay times.")
                .font(.caption)
                .foregroundStyle(WCTheme.secondaryInk)
                .multilineTextAlignment(.center)
            Button {
                showDumpPlacesSheet = true
            } label: {
                Label("Dump Places Into Trip", systemImage: "plus")
                    .font(.subheadline.weight(.bold))
                    .padding(.horizontal, 20)
                    .frame(height: 42)
                    .background(WCTheme.obsidian, in: Capsule())
                    .foregroundStyle(.white)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(WCTheme.subtlePill.opacity(0.6), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    // MARK: - Live Map Street Polyline Loader

    private func refreshMapStreetPolylines(for stops: [ItineraryStop]) async {
        guard stops.count > 1 else {
            streetPolylines = []
            if let only = stops.first {
                withAnimation {
                    mapCameraPosition = .region(
                        MKCoordinateRegion(
                            center: only.place.coordinate,
                            span: MKCoordinateSpan(latitudeDelta: 0.03, longitudeDelta: 0.03)
                        )
                    )
                }
            }
            return
        }

        withAnimation {
            mapCameraPosition = .automatic
        }

        var lines: [MKPolyline] = []
        for i in 0..<(stops.count - 1) {
            let req = MKDirections.Request()
            req.source = MKMapItem(placemark: MKPlacemark(coordinate: stops[i].place.coordinate))
            req.destination = MKMapItem(placemark: MKPlacemark(coordinate: stops[i + 1].place.coordinate))
            req.transportType = .automobile

            if let resp = try? await MKDirections(request: req).calculate(),
               let route = resp.routes.first {
                lines.append(route.polyline)
            } else {
                var pair = [stops[i].place.coordinate, stops[i + 1].place.coordinate]
                lines.append(MKPolyline(coordinates: &pair, count: 2))
            }
        }
        streetPolylines = lines
    }
}

// MARK: - Funliday-Style Stop Row (Natural On-Demand Map Focus + "Go Here" + Stay Duration Stepper!)

struct FunlidayStopTimelineCard: View {
    let orderNumber: Int
    let stop: ItineraryStop
    let isFocusedOnMap: Bool
    let routeSkyBlue: Color
    let onTapFocusMap: () -> Void
    let onTapDirectionsFromMe: () -> Void
    let onToggleCompleted: () -> Void
    let onTapEdit: () -> Void
    let onAdjustStay: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                // Tap Number Pin to center the top map right onto this stop!
                Button(action: onTapFocusMap) {
                    ZStack {
                        Circle()
                            .fill(stop.isCompleted ? Color.green : (isFocusedOnMap ? WCTheme.obsidian : routeSkyBlue))
                            .frame(width: 28, height: 28)
                        if stop.isCompleted {
                            Image(systemName: "checkmark")
                                .font(.system(size: 12, weight: .black))
                                .foregroundStyle(.white)
                        } else {
                            Text("\(orderNumber)")
                                .font(.system(size: 13, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                        }
                    }
                }
                .buttonStyle(.plain)

                TravelPhotoView(urlString: stop.place.resolvedPhotoURL, category: stop.place.category)
                    .frame(width: 60, height: 60)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .opacity(stop.isCompleted ? 0.65 : 1.0)

                VStack(alignment: .leading, spacing: 4) {
                    Text(stop.formattedTimeWindow)
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(stop.isCompleted ? .green : routeSkyBlue)

                    Text(stop.place.name)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(stop.isCompleted ? WCTheme.secondaryInk : WCTheme.obsidian)
                        .strikethrough(stop.isCompleted, color: WCTheme.secondaryInk)
                        .lineLimit(1)

                    Text("\(stop.place.category.rawValue) · \(stop.place.neighborhood)")
                        .font(.system(size: 12))
                        .foregroundStyle(WCTheme.secondaryInk)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                // 1-Tap Check-off (instantly advances iPhone Widget to your next stop!)
                Button(action: onToggleCompleted) {
                    Image(systemName: stop.isCompleted ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(stop.isCompleted ? Color.green : WCTheme.secondaryInk.opacity(0.45))
                        .frame(width: 32, height: 34)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(stop.isCompleted ? "Mark unvisited" : "Mark visited and advance widget")

                // On-Demand "How do I get here right now?" button (No forced step-by-step check-in!)
                Button(action: onTapDirectionsFromMe) {
                    Image(systemName: "location.north.line.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(routeSkyBlue)
                        .frame(width: 34, height: 34)
                        .background(routeSkyBlue.opacity(0.12), in: Circle())
                }
                .buttonStyle(.plain)
            }

            // Stay Duration (`逗留時間`) Ripple Stepper + Edit Button
            HStack(spacing: 8) {
                Image(systemName: "hourglass")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(WCTheme.secondaryInk)

                Text("Stay: **\(stop.formattedStayDuration)**")
                    .font(.system(size: 12, design: .rounded))
                    .foregroundStyle(WCTheme.obsidian)

                HStack(spacing: 4) {
                    Button {
                        onAdjustStay(-15)
                    } label: {
                        Text("-15m")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3.5)
                            .background(Color.white, in: Capsule())
                            .foregroundStyle(WCTheme.obsidian)
                    }
                    .buttonStyle(.plain)

                    Button {
                        onAdjustStay(15)
                    } label: {
                        Text("+15m")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3.5)
                            .background(Color.white, in: Capsule())
                            .foregroundStyle(WCTheme.obsidian)
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                Button(action: onTapEdit) {
                    Text("Edit")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundStyle(WCTheme.secondaryInk)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(WCTheme.subtlePill.opacity(0.8), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.white)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(isFocusedOnMap ? routeSkyBlue : Color.black.opacity(0.06), lineWidth: isFocusedOnMap ? 1.8 : 1)
                )
                .shadow(color: .black.opacity(0.04), radius: 8, y: 3)
        )
        .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .onTapGesture(perform: onTapFocusMap)
    }
}

// MARK: - Lightweight On-Demand Single-Leg Directions Sheet (Opened ONLY when you tap a transit pill or 'Go Here'!)

struct OnDemandLegRouteSheet: View {
    @Environment(\.dismiss) private var dismiss
    let item: LegDirectionsSheetItem

    @State private var transportMode: InAppTransportMode = .driving
    @State private var legInfo: RouteLegInfo? = nil
    @State private var isLoading: Bool = true
    @State private var cameraPosition: MapCameraPosition = .automatic

    private let routeSkyBlue = Color(red: 0.11, green: 0.66, blue: 1.0)

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Map(position: $cameraPosition) {
                    UserAnnotation()

                    if let poly = legInfo?.polyline {
                        MapPolyline(poly)
                            .stroke(routeSkyBlue, style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                    }

                    if let from = item.fromPlace {
                        Annotation(from.name, coordinate: from.coordinate) {
                            Circle()
                                .fill(WCTheme.obsidian)
                                .frame(width: 16, height: 16)
                                .overlay(Circle().strokeBorder(Color.white, lineWidth: 3))
                        }
                    }

                    Annotation(item.toPlace.name, coordinate: item.toPlace.coordinate) {
                        TravelPhotoView(urlString: item.toPlace.resolvedPhotoURL, category: item.toPlace.category)
                            .frame(width: 48, height: 48)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(Color.white, lineWidth: 2.5)
                            )
                            .shadow(radius: 5)
                    }
                }
                .mapControls {
                    MapUserLocationButton()
                    MapCompass()
                }
                .frame(height: 250)

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.fromPlace.map { "\($0.name) → \(item.toPlace.name)" } ?? "My Location → \(item.toPlace.name)")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(WCTheme.obsidian)
                                .lineLimit(2)

                            if isLoading {
                                Text("Calculating route...")
                                    .font(.caption)
                                    .foregroundStyle(WCTheme.secondaryInk)
                            } else if let leg = legInfo {
                                Text("\(leg.formattedDuration) · \(leg.formattedDistance)")
                                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                                    .foregroundStyle(routeSkyBlue)
                            }
                        }

                        Spacer()

                        Picker("Mode", selection: $transportMode) {
                            ForEach(InAppTransportMode.allCases) { mode in
                                Label(mode.rawValue, systemImage: mode.icon).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 135)
                        .onChange(of: transportMode) { _, _ in
                            Task { await loadLegRoute() }
                        }
                    }

                    Divider()

                    if isLoading {
                        HStack {
                            Spacer()
                            ProgressView()
                            Spacer()
                        }
                        .padding(.vertical, 24)
                    } else if let steps = legInfo?.steps, !steps.isEmpty {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 10) {
                                ForEach(Array(steps.enumerated()), id: \.element.id) { idx, step in
                                    HStack(alignment: .top, spacing: 10) {
                                        Text("\(idx + 1)")
                                            .font(.caption2.weight(.black))
                                            .foregroundStyle(.white)
                                            .frame(width: 20, height: 20)
                                            .background(routeSkyBlue, in: Circle())

                                        Text(step.instructions)
                                            .font(.subheadline)
                                            .foregroundStyle(WCTheme.obsidian)

                                        Spacer()

                                        Text(step.formattedDistance)
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(WCTheme.secondaryInk)
                                    }
                                }
                            }
                        }
                    } else {
                        Text(item.toPlace.insiderTip.isEmpty ? item.toPlace.summary : item.toPlace.insiderTip)
                            .font(.subheadline)
                            .foregroundStyle(WCTheme.secondaryInk)
                        Spacer()
                    }
                }
                .padding(18)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Color.white)
            }
            .navigationTitle("Route Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.bold)
                }
            }
            .task {
                LocationPermissionHelper.shared.requestIfNeeded()
                await loadLegRoute()
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func loadLegRoute() async {
        isLoading = true
        defer { isLoading = false }

        let req = MKDirections.Request()
        if let from = item.fromPlace {
            req.source = MKMapItem(placemark: MKPlacemark(coordinate: from.coordinate))
        } else {
            req.source = MKMapItem.forCurrentLocation()
        }
        req.destination = MKMapItem(placemark: MKPlacemark(coordinate: item.toPlace.coordinate))
        req.transportType = transportMode.mkType

        if let resp = try? await MKDirections(request: req).calculate(),
           let primary = resp.routes.first {
            let steps = primary.steps
                .filter { !$0.instructions.trimmingCharacters(in: .whitespaces).isEmpty }
                .map { RouteStepItem(instructions: $0.instructions, distanceMeters: $0.distance) }
            legInfo = RouteLegInfo(
                fromName: item.fromPlace?.name ?? "Current Location",
                toName: item.toPlace.name,
                distanceMeters: primary.distance,
                expectedTravelTime: primary.expectedTravelTime,
                polyline: primary.polyline,
                steps: steps
            )
            withAnimation { cameraPosition = .automatic }
        } else if let from = item.fromPlace {
            let locA = CLLocation(latitude: from.latitude, longitude: from.longitude)
            let locB = CLLocation(latitude: item.toPlace.latitude, longitude: item.toPlace.longitude)
            let dist = locA.distance(from: locB) * 1.3
            let speed = transportMode == .walking ? 75.0 : 420.0
            var pair = [from.coordinate, item.toPlace.coordinate]
            legInfo = RouteLegInfo(
                fromName: from.name,
                toName: item.toPlace.name,
                distanceMeters: dist,
                expectedTravelTime: (dist / speed) * 60.0,
                polyline: MKPolyline(coordinates: &pair, count: 2),
                steps: []
            )
            withAnimation { cameraPosition = .automatic }
        } else {
            withAnimation {
                cameraPosition = .region(
                    MKCoordinateRegion(
                        center: item.toPlace.coordinate,
                        span: MKCoordinateSpan(latitudeDelta: 0.015, longitudeDelta: 0.015)
                    )
                )
            }
        }
    }
}

// MARK: - Edit Stop Sheet (Includes Exact Stay Duration Slider!)

struct EditStopSheet: View {
    @Environment(TravelStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let trip: Trip
    @State var stop: ItineraryStop
    @State private var stayMins: Double = 75

    private let quickStays = [30, 45, 60, 90, 120, 180]

    var body: some View {
        NavigationStack {
            Form {
                Section("Destination") {
                    LabeledContent("Place", value: stop.place.name)
                    LabeledContent("Area", value: "\(stop.place.neighborhood), \(stop.place.city)")
                }

                Section("Day & Stay Duration (逗留時間)") {
                    Picker("Assigned Day", selection: $stop.dayNumber) {
                        ForEach(1...max(1, trip.totalDays), id: \.self) { d in
                            Text("Day \(d)").tag(d)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Stay Duration")
                            Spacer()
                            Text("\(Int(stayMins)) min (\(formatStay(Int(stayMins))))")
                                .fontWeight(.bold)
                        }
                        Slider(value: $stayMins, in: 15...240, step: 15)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(quickStays, id: \.self) { m in
                                    Button(formatStay(m)) {
                                        stayMins = Double(m)
                                    }
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(
                                        Int(stayMins) == m ? WCTheme.obsidian : WCTheme.subtlePill,
                                        in: Capsule()
                                    )
                                    .foregroundStyle(Int(stayMins) == m ? .white : WCTheme.obsidian)
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }

                Section("Notes & Budget") {
                    Toggle("Must-Visit Priority ★", isOn: $stop.isMustVisit)
                    HStack {
                        Text("Estimated Cost ($)")
                        Spacer()
                        TextField("Cost", value: $stop.estimatedCost, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                    }
                    TextField("Custom Notes", text: $stop.customNotes, axis: .vertical)
                        .lineLimit(2...5)
                }

                Section {
                    Button(role: .destructive) {
                        store.deleteStop(in: trip.id, stopID: stop.id)
                        dismiss()
                    } label: {
                        Label("Remove Stop from Trip", systemImage: "trash")
                    }
                }
            }
            .navigationTitle("Edit Stop & Stay Time")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                stayMins = Double(stop.effectiveStayMinutes)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        stop.stayDurationMinutes = Int(stayMins)
                        store.updateStop(in: trip.id, updatedStop: stop)
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
    }

    private func formatStay(_ mins: Int) -> String {
        if mins >= 60 {
            let h = mins / 60
            let m = mins % 60
            return m == 0 ? "\(h)h" : "\(h)h \(m)m"
        }
        return "\(mins)m"
    }
}

// MARK: - Funliday "Dump All Places" Batch Adder & Auto-Optimizer Sheet!

struct DumpPlacesBatchSheet: View {
    @Environment(TravelStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let trip: Trip
    let defaultDay: Int

    @State private var inputTab: Int = 0
    @State private var searchQuery: String = ""
    @State private var mapResults: [RecommendedPlace] = []
    @State private var isSearching: Bool = false

    @State private var selectedBucket: [RecommendedPlace] = []
    @State private var rawPastedList: String = ""
    @State private var isBatchOptimizing: Bool = false
    @State private var autoOptimizeWholeTripAfterDump: Bool = true

    private var cityRecommendations: [RecommendedPlace] {
        let matches = store.curatedAndDiscoveredPlaces.filter {
            $0.source != .flight &&
            $0.city.caseInsensitiveCompare(trip.destinationCity) == .orderedSame
        }
        if searchQuery.isEmpty {
            return matches
        }
        return matches.filter {
            $0.name.localizedCaseInsensitiveContains(searchQuery) ||
            $0.category.rawValue.localizedCaseInsensitiveContains(searchQuery)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Mode", selection: $inputTab) {
                    Text("Search & Multi-Pick").tag(0)
                    Text("Paste List of Places").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)

                if !selectedBucket.isEmpty && inputTab == 0 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(selectedBucket) { item in
                                HStack(spacing: 5) {
                                    Text(item.name)
                                        .font(.caption.weight(.bold))
                                        .lineLimit(1)
                                    Button {
                                        selectedBucket.removeAll { $0.id == item.id }
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.caption)
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(WCTheme.obsidian, in: Capsule())
                                .foregroundStyle(.white)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 8)
                    }
                }

                if inputTab == 0 {
                    List {
                        Section {
                            HStack {
                                Image(systemName: "magnifyingglass")
                                    .foregroundStyle(.secondary)
                                TextField("Search any spot in \(trip.destinationCity)...", text: $searchQuery)
                                    .submitLabel(.search)
                                    .onSubmit { runLiveSearch() }
                                if isSearching {
                                    ProgressView()
                                } else if !searchQuery.isEmpty {
                                    Button("Search") { runLiveSearch() }
                                        .font(.caption.weight(.bold))
                                }
                            }
                        }

                        Section {
                            Toggle("Auto-optimize route & stay times after adding", isOn: $autoOptimizeWholeTripAfterDump)
                                .font(.subheadline)
                        }

                        if !mapResults.isEmpty {
                            Section("Live Map Results in \(trip.destinationCity)") {
                                ForEach(mapResults) { place in
                                    bucketSelectRow(place: place)
                                }
                            }
                        }

                        Section("Recommended in \(trip.destinationCity)") {
                            ForEach(cityRecommendations) { place in
                                bucketSelectRow(place: place)
                            }
                        }
                    }
                } else {
                    Form {
                        Section("Paste All Places You Want to Visit (One per line or comma-separated)") {
                            TextEditor(text: $rawPastedList)
                                .frame(minHeight: 150)
                                .overlay(alignment: .topLeading) {
                                    if rawPastedList.isEmpty {
                                        Text("Example:\nBánh Xèo Bà Dưỡng\nMy Khe Beach\nCộng Cà Phê\nMarble Mountains\nLady Buddha\nDragon Bridge")
                                            .font(.subheadline)
                                            .foregroundStyle(.tertiary)
                                            .padding(.top, 8)
                                            .padding(.leading, 4)
                                            .allowsHitTesting(false)
                                    }
                                }
                        }

                        Section {
                            Toggle("Auto-cluster across \(trip.totalDays) days & optimize route", isOn: $autoOptimizeWholeTripAfterDump)
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    commitDumpedPlaces()
                } label: {
                    HStack(spacing: 8) {
                        if isBatchOptimizing {
                            ProgressView().tint(.white)
                            Text("Geocoding & Optimizing Route...")
                        } else {
                            Image(systemName: "sparkles")
                            Text(autoOptimizeWholeTripAfterDump
                                 ? "Dump & Optimize Best Route"
                                 : "Add Selected Places")
                        }
                    }
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(WCTheme.obsidian, in: Capsule())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                }
                .background(.ultraThinMaterial)
                .disabled(isBatchOptimizing || (inputTab == 0 ? selectedBucket.isEmpty : rawPastedList.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
            }
            .navigationTitle("Dump Places Into Trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func bucketSelectRow(place: RecommendedPlace) -> some View {
        let isPicked = selectedBucket.contains { $0.name.caseInsensitiveCompare(place.name) == .orderedSame }
        return Button {
            if isPicked {
                selectedBucket.removeAll { $0.name.caseInsensitiveCompare(place.name) == .orderedSame }
            } else {
                selectedBucket.append(place)
            }
        } label: {
            HStack(spacing: 12) {
                TravelPhotoView(urlString: place.resolvedPhotoURL, category: place.category)
                    .frame(width: 46, height: 46)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(place.name)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(WCTheme.obsidian)
                        .lineLimit(1)
                    Text("\(place.category.rawValue) · Stay ~\(place.formattedDuration)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: isPicked ? "checkmark.circle.fill" : "plus.circle")
                    .font(.title3)
                    .foregroundStyle(isPicked ? Color.green : WCTheme.obsidian)
            }
        }
        .buttonStyle(.plain)
    }

    private func runLiveSearch() {
        Task {
            isSearching = true
            defer { isSearching = false }
            mapResults = (try? await MapSearchService.shared.searchPlaces(
                query: searchQuery,
                cityHint: trip.destinationCity
            )) ?? []
        }
    }

    private func commitDumpedPlaces() {
        Task {
            isBatchOptimizing = true
            defer { isBatchOptimizing = false }

            var placesToAdd: [RecommendedPlace] = []
            if inputTab == 0 {
                placesToAdd = selectedBucket
            } else {
                let rawTokens = rawPastedList
                    .components(separatedBy: CharacterSet(charactersIn: "\n,，、;"))
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }

                placesToAdd = await RouteOptimizerService.shared.batchResolvePlaces(
                    names: rawTokens,
                    city: trip.destinationCity,
                    curatedPool: store.curatedAndDiscoveredPlaces
                )
            }

            for place in placesToAdd {
                store.addPlaceToTrip(
                    place: place,
                    tripID: trip.id,
                    dayNumber: defaultDay,
                    startTime: place.category.bestDefaultTimeSlot,
                    notes: place.insiderTip,
                    estimatedCost: store.estimatedCost(for: place.priceLevel),
                    isMustVisit: true
                )
            }

            if autoOptimizeWholeTripAfterDump {
                if trip.totalDays > 1 && placesToAdd.count >= 3 {
                    await store.optimizeWholeTripAsync(in: trip.id)
                } else {
                    await store.optimizeDayRouteAsync(in: trip.id, day: defaultDay)
                }
            }

            dismiss()
        }
    }
}
