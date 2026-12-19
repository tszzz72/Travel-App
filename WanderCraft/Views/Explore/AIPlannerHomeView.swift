import SwiftUI
import MapKit
import SafariServices

struct InAppWebReaderSheet: UIViewControllerRepresentable, Identifiable {
    let id = UUID()
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let vc = SFSafariViewController(url: url)
        vc.preferredControlTintColor = UIColor(red: 0.08, green: 0.09, blue: 0.13, alpha: 1.0)
        return vc
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

enum ResearchResultFilter: String, CaseIterable, Identifiable {
    case fullPlan = "Day-by-Day"
    case mustEat = "Must-Eat"
    case mustPlay = "Must-Play"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .fullPlan: return "calendar"
        case .mustEat: return "fork.knife"
        case .mustPlay: return "sparkles"
        }
    }
}

enum PlannerEntryMode: String, CaseIterable, Identifiable {
    case aiResearch = "AI Suggest"
    case dumpMyPlaces = "Dump My Places"

    var id: String { rawValue }
}

struct AIPlannerHomeView: View {
    @Environment(TravelStore.self) private var store

    @State private var entryMode: PlannerEntryMode = .aiResearch
    @State private var destination: String = "Da Nang"
    @State private var days: Int = 3
    @State private var flightSchedule = FlightScheduleInput()
    @State private var arrivalTimeDate: Date = Self.makeDate(hour: 8, minute: 55)
    @State private var departureTimeDate: Date = Self.makeDate(hour: 18, minute: 5)
    @State private var isLookingUpArrivalFlight: Bool = false
    @State private var isLookingUpDepartureFlight: Bool = false

    @State private var selectedVibes: Set<String> = ["Local Street Food", "Scenic & Beaches"]
    @State private var extraPrompt: String = ""
    @State private var isComposerCollapsed: Bool = false
    @State private var errorMessage: String? = nil

    // "Dump My Places" bucket state
    @State private var dumpedBucket: [RecommendedPlace] = []
    @State private var dumpSearchText: String = ""
    @State private var dumpSearchResults: [RecommendedPlace] = []
    @State private var rawBulkText: String = ""
    @State private var showBulkPasteBox: Bool = false
    @State private var createdOptimizedTrip: Trip? = nil

    @State private var resultFilter: ResearchResultFilter = .fullPlan
    @State private var selectedPlaceForDetail: RecommendedPlace? = nil
    @State private var activeCitationURL: InAppWebReaderSheet? = nil
    @State private var showSourcesList: Bool = false
    @State private var launchedNavigatorTrip: Trip? = nil
    @State private var showAccountSheet: Bool = false

    private let quickCities = ["Da Nang", "Hoi An", "Osaka", "Taipei", "Bangkok", "Tokyo", "Seoul"]
    private let quickDayOptions = [2, 3, 4, 5, 7]
    private let vibeOptions: [(label: String, icon: String)] = [
        ("Local Street Food", "fork.knife"),
        ("Must-Try Restaurants", "flame.fill"),
        ("Chill Cafes", "cup.and.saucer.fill"),
        ("Scenic & Beaches", "sun.horizon.fill"),
        ("Hidden Gems", "sparkles"),
        ("Culture & Nightlife", "lantern.fill")
    ]

    private static func makeDate(hour: Int, minute: Int) -> Date {
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = hour
        comps.minute = minute
        return Calendar.current.date(from: comps) ?? Date()
    }

    private static func minutesFromMidnight(for date: Date) -> Int {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (comps.hour ?? 12) * 60 + (comps.minute ?? 0)
    }

    private static func dateFromMinutes(_ totalMinutes: Int) -> Date {
        let clamped = ((totalMinutes % 1440) + 1440) % 1440
        return makeDate(hour: clamped / 60, minute: clamped % 60)
    }

    var body: some View {
        ZStack {
            WCTheme.canvas.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    topTitleBar

                    // 1. Prompt-First Trip & Flight Request Card
                    if isComposerCollapsed, let result = store.activeResearchResult {
                        collapsedPromptSummaryBar(result: result)
                    } else {
                        tripPromptComposerCard
                    }

                    // 2. Live Web Research Loading Card
                    if store.isGeneratingAI {
                        liveResearchProgressCard
                    }

                    if let errorMessage {
                        HStack(spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Text(errorMessage)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(WCTheme.obsidian)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }

                    // 3. Researched Eat & Play Dossier
                    if let result = store.activeResearchResult, !store.isGeneratingAI {
                        researchDossierSection(result: result)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 108)
            }
        }
        .task {
            if flightSchedule.arrivalLookupInfo == nil {
                if let live1 = try? await store.lookupFlightSchedule(code: flightSchedule.arrivalFlightNumber) {
                    flightSchedule.arrivalLookupInfo = live1
                    flightSchedule.arrivalTimeMinutesFromMidnight = live1.arrivalMinutes
                    arrivalTimeDate = Self.dateFromMinutes(live1.arrivalMinutes)
                }
                if let live2 = try? await store.lookupFlightSchedule(code: flightSchedule.departureFlightNumber) {
                    flightSchedule.departureLookupInfo = live2
                    flightSchedule.departureTimeMinutesFromMidnight = live2.departureMinutes
                    departureTimeDate = Self.dateFromMinutes(live2.departureMinutes)
                }
            }
        }
        .onChange(of: arrivalTimeDate) { _, newDate in
            flightSchedule.arrivalTimeMinutesFromMidnight = Self.minutesFromMidnight(for: newDate)
        }
        .onChange(of: departureTimeDate) { _, newDate in
            flightSchedule.departureTimeMinutesFromMidnight = Self.minutesFromMidnight(for: newDate)
        }
        .sheet(item: $selectedPlaceForDetail) { place in
            PlaceDetailSheet(
                place: place,
                onAddToTrip: {
                    selectedPlaceForDetail = nil
                }
            )
        }
        .sheet(item: $activeCitationURL) { reader in
            reader.ignoresSafeArea()
        }
        .sheet(isPresented: $showAccountSheet) {
            AccountAuthSheet()
        }
        .fullScreenCover(item: $launchedNavigatorTrip) { savedTrip in
            InAppTripNavigatorView(tripID: savedTrip.id, stops: savedTrip.stops)
        }
        .fullScreenCover(item: $createdOptimizedTrip) { trip in
            NavigationStack {
                TripDetailView(tripID: trip.id)
            }
        }
    }

    // MARK: - Top Header

    private var topTitleBar: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("WanderCraft AI")
                    .font(.system(size: 26, weight: .black, design: .rounded))
                    .tracking(-0.5)
                    .foregroundStyle(WCTheme.obsidian)
                Text("Destination + Days + Flights → Smart Eat & Play Plan")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(WCTheme.secondaryInk)
            }

            Spacer()

            HStack(spacing: 8) {
                Button {
                    store.selectedTab = 2
                } label: {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(store.isRealLLMActive ? WCTheme.mintSticker : Color.orange)
                            .frame(width: 7, height: 7)
                        Text(store.activeAIBadgeTitle)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                    .background(Color.white, in: Capsule())
                    .foregroundStyle(WCTheme.obsidian)
                    .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
                }
                .buttonStyle(.plain)

                Button {
                    showAccountSheet = true
                } label: {
                    GoogleUserAvatarBadge(user: store.currentUser, size: 32)
                        .shadow(color: .black.opacity(0.07), radius: 6, y: 2)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(store.isSignedIn ? "Google Account" : "Sign in with Google")
            }
        }
        .padding(.horizontal, 4)
    }

    // MARK: - Prompt-First Trip & Flight Composer Card

    private var tripPromptComposerCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Mode Switcher: AI Suggest vs Dump My Places (Funliday Route Optimizer!)
            HStack(spacing: 4) {
                ForEach(PlannerEntryMode.allCases) { mode in
                    let active = entryMode == mode
                    Button {
                        withAnimation(.snappy) {
                            entryMode = mode
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: mode == .aiResearch ? "sparkles" : "point.topleft.down.to.point.bottomright.curvepath.fill")
                                .font(.system(size: 12, weight: .bold))
                            Text(mode.rawValue)
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(active ? WCTheme.obsidian : Color.clear, in: Capsule())
                        .foregroundStyle(active ? .white : WCTheme.secondaryInk)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(WCTheme.subtlePill, in: Capsule())

            // Step 1: Where are you going?
            VStack(alignment: .leading, spacing: 8) {
                Label("1. Where are you traveling?", systemImage: "mappin.and.ellipse")
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(WCTheme.obsidian)

                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(WCTheme.secondaryInk)
                    TextField("Enter city (e.g. Da Nang, Osaka, Taipei)", text: $destination)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .submitLabel(.done)

                    if !destination.isEmpty {
                        Button {
                            destination = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .frame(height: 46)
                .background(WCTheme.subtlePill, in: RoundedRectangle(cornerRadius: 15, style: .continuous))

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(quickCities, id: \.self) { city in
                            let active = destination.caseInsensitiveCompare(city) == .orderedSame
                            Button {
                                destination = city
                            } label: {
                                Text(city)
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 12)
                                    .frame(height: 29)
                                    .background(active ? WCTheme.obsidian : WCTheme.subtlePill, in: Capsule())
                                    .foregroundStyle(active ? .white : WCTheme.secondaryInk)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            // Step 2: How many days?
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label("2. How many days?", systemImage: "calendar")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(WCTheme.obsidian)
                    Spacer()
                    HStack(spacing: 10) {
                        Button {
                            days = max(1, days - 1)
                        } label: {
                            Image(systemName: "minus")
                                .font(.system(size: 11, weight: .black))
                                .frame(width: 26, height: 26)
                                .background(WCTheme.subtlePill, in: Circle())
                        }
                        .buttonStyle(.plain)

                        Text("\(days) \(days == 1 ? "Day" : "Days")")
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .frame(minWidth: 58)

                        Button {
                            days = min(14, days + 1)
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 11, weight: .black))
                                .frame(width: 26, height: 26)
                                .background(WCTheme.subtlePill, in: Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    .foregroundStyle(WCTheme.obsidian)
                }

                HStack(spacing: 8) {
                    ForEach(quickDayOptions, id: \.self) { opt in
                        let active = days == opt
                        Button {
                            days = opt
                        } label: {
                            Text("\(opt)d")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .frame(maxWidth: .infinity)
                                .frame(height: 35)
                                .background(active ? WCTheme.obsidian : WCTheme.subtlePill, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                                .foregroundStyle(active ? .white : WCTheme.obsidian)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Step 3: Flight Times (So Day 1 & Last Day start/end at the exact right hour!)
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("3. Your Flight Schedule", systemImage: "airplane")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(WCTheme.obsidian)
                    Spacer()
                    Toggle("", isOn: $flightSchedule.includeFlights.animation(.snappy))
                        .labelsHidden()
                        .tint(WCTheme.obsidian)
                }

                if flightSchedule.includeFlights {
                    VStack(spacing: 10) {
                        // Outbound Arrival Row + Auto Flight Lookup!
                        VStack(alignment: .leading, spacing: 7) {
                            HStack(spacing: 8) {
                                Image(systemName: "airplane.arrival")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(WCTheme.obsidian)
                                    .frame(width: 20)

                                Text("Outbound")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundStyle(WCTheme.obsidian)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)

                                TextField("e.g. UO552, CX504, SQ891", text: $flightSchedule.arrivalFlightNumber)
                                    .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                                    .textInputAutocapitalization(.characters)
                                    .autocorrectionDisabled()
                                    .submitLabel(.search)
                                    .onSubmit { performFlightLookup(isArrival: true) }
                                    .padding(.horizontal, 9)
                                    .frame(height: 32)
                                    .background(Color.white, in: RoundedRectangle(cornerRadius: 8))

                                Button {
                                    performFlightLookup(isArrival: true)
                                } label: {
                                    if isLookingUpArrivalFlight {
                                        ProgressView().scaleEffect(0.7)
                                            .frame(width: 48, height: 30)
                                    } else {
                                        Text("Lookup")
                                            .font(.system(size: 11, weight: .bold, design: .rounded))
                                            .lineLimit(1)
                                            .fixedSize(horizontal: true, vertical: false)
                                            .padding(.horizontal, 9)
                                            .frame(height: 30)
                                            .background(WCTheme.obsidian, in: Capsule())
                                            .foregroundStyle(.white)
                                    }
                                }
                                .buttonStyle(.plain)

                                DatePicker("", selection: $arrivalTimeDate, displayedComponents: .hourAndMinute)
                                    .labelsHidden()
                            }

                            if let info = flightSchedule.arrivalLookupInfo {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("✈️ \(info.airlineName) · **\(info.routeBadge)** · Dep \(info.formattedDeparture) → Lands **\(info.formattedArrival)**")
                                        .font(.system(size: 11))
                                        .foregroundStyle(WCTheme.obsidian)
                                    HStack(spacing: 6) {
                                        Text("🟢 \(info.lookupSource)")
                                            .font(.system(size: 10, weight: .bold, design: .rounded))
                                            .foregroundStyle(Color(red: 0.12, green: 0.58, blue: 0.32))
                                        if let term = info.terminalAndGate {
                                            Text("· \(term)")
                                                .font(.system(size: 10, weight: .semibold))
                                                .foregroundStyle(WCTheme.secondaryInk)
                                                .lineLimit(1)
                                        }
                                    }
                                }
                                .padding(.leading, 28)
                            }

                            Text("→ ~90m airport & hotel drop-off · Day 1 starts around **\(flightSchedule.formattedDay1StartTime)**")
                                .font(.system(size: 11))
                                .foregroundStyle(WCTheme.secondaryInk)
                                .padding(.leading, 28)
                        }
                        .padding(11)
                        .background(WCTheme.subtlePill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                        // Return Departure Row + Auto Flight Lookup!
                        VStack(alignment: .leading, spacing: 7) {
                            HStack(spacing: 8) {
                                Image(systemName: "airplane.departure")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(WCTheme.obsidian)
                                    .frame(width: 20)

                                Text("Return")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundStyle(WCTheme.obsidian)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)

                                TextField("e.g. UO553, CX505", text: $flightSchedule.departureFlightNumber)
                                    .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                                    .textInputAutocapitalization(.characters)
                                    .autocorrectionDisabled()
                                    .submitLabel(.search)
                                    .onSubmit { performFlightLookup(isArrival: false) }
                                    .padding(.horizontal, 9)
                                    .frame(height: 32)
                                    .background(Color.white, in: RoundedRectangle(cornerRadius: 8))

                                Button {
                                    performFlightLookup(isArrival: false)
                                } label: {
                                    if isLookingUpDepartureFlight {
                                        ProgressView().scaleEffect(0.7)
                                            .frame(width: 48, height: 30)
                                    } else {
                                        Text("Lookup")
                                            .font(.system(size: 11, weight: .bold, design: .rounded))
                                            .lineLimit(1)
                                            .fixedSize(horizontal: true, vertical: false)
                                            .padding(.horizontal, 9)
                                            .frame(height: 30)
                                            .background(WCTheme.obsidian, in: Capsule())
                                            .foregroundStyle(.white)
                                    }
                                }
                                .buttonStyle(.plain)

                                DatePicker("", selection: $departureTimeDate, displayedComponents: .hourAndMinute)
                                    .labelsHidden()
                            }

                            if let info = flightSchedule.departureLookupInfo {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("🛫 \(info.airlineName) · **\(info.routeBadge)** · Departs **\(info.formattedDeparture)** → Lands \(info.formattedArrival)")
                                        .font(.system(size: 11))
                                        .foregroundStyle(WCTheme.obsidian)
                                    HStack(spacing: 6) {
                                        Text("🟢 \(info.lookupSource)")
                                            .font(.system(size: 10, weight: .bold, design: .rounded))
                                            .foregroundStyle(Color(red: 0.12, green: 0.58, blue: 0.32))
                                        if let term = info.terminalAndGate {
                                            Text("· \(term)")
                                                .font(.system(size: 10, weight: .semibold))
                                                .foregroundStyle(WCTheme.secondaryInk)
                                                .lineLimit(1)
                                        }
                                    }
                                }
                                .padding(.leading, 28)
                            }

                            Text("→ 3h airport buffer · Day \(days) wraps up by **\(flightSchedule.formattedLastDayCutoffTime)**")
                                .font(.system(size: 11))
                                .foregroundStyle(WCTheme.secondaryInk)
                                .padding(.leading, 28)
                        }
                        .padding(11)
                        .background(WCTheme.subtlePill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
            }

            // Step 4: Either AI Vibe Focus OR Funliday "Dump All Places You Want to Go" Bucket!
            if entryMode == .aiResearch {
                VStack(alignment: .leading, spacing: 8) {
                    Label("4. What do you want to eat & do?", systemImage: "sparkles")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(WCTheme.obsidian)

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(vibeOptions, id: \.label) { item in
                            let selected = selectedVibes.contains(item.label)
                            Button {
                                if selected {
                                    selectedVibes.remove(item.label)
                                } else {
                                    selectedVibes.insert(item.label)
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: item.icon)
                                        .font(.system(size: 11, weight: .bold))
                                    Text(item.label)
                                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                                        .lineLimit(1)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 11)
                                .frame(height: 35)
                                .background(
                                    selected ? WCTheme.obsidian.opacity(0.10) : WCTheme.subtlePill,
                                    in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .strokeBorder(selected ? WCTheme.obsidian : .clear, lineWidth: 1.5)
                                )
                                .foregroundStyle(WCTheme.obsidian)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    TextField("Optional note (e.g. love seafood, coconut coffee, avoid crowds)", text: $extraPrompt)
                        .font(.system(size: 13.5))
                        .padding(.horizontal, 13)
                        .frame(height: 40)
                        .background(WCTheme.subtlePill, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                }

                // Primary Research CTA Button
                Button {
                    triggerResearch()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 16, weight: .bold))
                        Text("Research Best Eats & Things to Do")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(WCTheme.obsidian, in: Capsule())
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.16), radius: 14, y: 6)
                }
                .buttonStyle(.plain)
                .disabled(store.isGeneratingAI || destination.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            } else {
                dumpPlacesComposerSection
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.06), radius: 18, y: 8)
        )
    }

    // MARK: - Funliday "Dump All My Places -> Optimize Route & Stay Times" Section

    private var dumpPlacesComposerSection: some View {
        let citySuggestions = store.curatedAndDiscoveredPlaces.filter {
            $0.source != .flight &&
            $0.city.caseInsensitiveCompare(destination.trimmingCharacters(in: .whitespaces)) == .orderedSame
        }

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("4. Dump all places you want to visit", systemImage: "tray.and.arrow.down.fill")
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(WCTheme.obsidian)
                Spacer()
                Button(showBulkPasteBox ? "Search Mode" : "Paste List") {
                    withAnimation(.snappy) { showBulkPasteBox.toggle() }
                }
                .font(.caption.weight(.bold))
                .foregroundStyle(Color(red: 0.91, green: 0.45, blue: 0.12))
            }

            if showBulkPasteBox {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Paste or type place names (one per line or comma-separated):")
                        .font(.caption)
                        .foregroundStyle(WCTheme.secondaryInk)
                    TextEditor(text: $rawBulkText)
                        .font(.subheadline)
                        .frame(height: 110)
                        .padding(8)
                        .background(WCTheme.subtlePill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            } else {
                // Live Search Input to Dump Any Spot into Bucket
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(WCTheme.secondaryInk)
                    TextField("Search & add spots in \(destination)...", text: $dumpSearchText)
                        .font(.subheadline)
                        .submitLabel(.search)
                        .onSubmit { searchForDumpBucket() }

                    if !dumpSearchText.isEmpty {
                        Button("Find") { searchForDumpBucket() }
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(WCTheme.obsidian, in: Capsule())
                            .foregroundStyle(.white)
                    }
                }
                .padding(.horizontal, 12)
                .frame(height: 42)
                .background(WCTheme.subtlePill, in: RoundedRectangle(cornerRadius: 13, style: .continuous))

                // Live Search Results
                if !dumpSearchResults.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(dumpSearchResults) { item in
                                let added = dumpedBucket.contains { $0.name.caseInsensitiveCompare(item.name) == .orderedSame }
                                Button {
                                    toggleInDumpBucket(item)
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: added ? "checkmark.circle.fill" : "plus.circle.fill")
                                            .foregroundStyle(added ? .green : WCTheme.obsidian)
                                        Text("\(item.name) (\(item.formattedDuration))")
                                            .font(.caption.weight(.bold))
                                            .lineLimit(1)
                                    }
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 7)
                                    .background(WCTheme.subtlePill, in: Capsule())
                                    .foregroundStyle(WCTheme.obsidian)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                // Quick-Tap Popular Spots for Current Destination
                if !citySuggestions.isEmpty {
                    Text("Quick-tap popular \(destination) spots to throw in:")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(WCTheme.secondaryInk)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 7) {
                            ForEach(citySuggestions) { spot in
                                let added = dumpedBucket.contains { $0.name.caseInsensitiveCompare(spot.name) == .orderedSame }
                                Button {
                                    toggleInDumpBucket(spot)
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: added ? "checkmark" : "plus")
                                            .font(.system(size: 10, weight: .black))
                                        Text(spot.name)
                                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                            .lineLimit(1)
                                    }
                                    .padding(.horizontal, 11)
                                    .frame(height: 30)
                                    .background(
                                        added ? WCTheme.obsidian : WCTheme.subtlePill,
                                        in: Capsule()
                                    )
                                    .foregroundStyle(added ? .white : WCTheme.obsidian)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }

            // Dumped Bucket List with Individual Stay Duration (`逗留時間`) Pills!
            if !dumpedBucket.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Your Bucket (\(dumpedBucket.count) places) — adjust stay time if needed:")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(WCTheme.obsidian)

                    ForEach(Array(dumpedBucket.enumerated()), id: \.element.id) { idx, place in
                        HStack(spacing: 8) {
                            Text("\(place.name)")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(WCTheme.obsidian)
                                .lineLimit(1)

                            Spacer()

                            // Stay duration quick adjustment
                            Button {
                                dumpedBucket[idx].suggestedDurationMinutes = max(15, place.suggestedDurationMinutes - 15)
                            } label: {
                                Image(systemName: "minus.circle")
                                    .font(.caption)
                            }
                            .buttonStyle(.plain)

                            Text(place.formattedDuration)
                                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                .frame(minWidth: 44)

                            Button {
                                dumpedBucket[idx].suggestedDurationMinutes = min(300, place.suggestedDurationMinutes + 15)
                            } label: {
                                Image(systemName: "plus.circle")
                                    .font(.caption)
                            }
                            .buttonStyle(.plain)

                            Button {
                                dumpedBucket.remove(at: idx)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(WCTheme.subtlePill.opacity(0.75), in: RoundedRectangle(cornerRadius: 11))
                    }
                }
            }

            // Signature Warm Peach/Orange "✨ Optimize Trip" CTA Button (Uploaded Screenshot Style!)
            Button {
                triggerDumpAndOptimize()
            } label: {
                HStack(spacing: 9) {
                    if store.isOptimizingRoute {
                        ProgressView()
                            .tint(Color(red: 0.91, green: 0.45, blue: 0.12))
                        Text("Clustering & Optimizing Smoothest Route...")
                    } else {
                        Image(systemName: "sparkles")
                        Text("Optimize Trip Route & Stay Times")
                    }
                }
                .font(.system(size: 15.5, weight: .bold, design: .rounded))
                .foregroundStyle(Color(red: 0.91, green: 0.45, blue: 0.12))
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(
                    Capsule()
                        .fill(Color(red: 1.0, green: 0.945, blue: 0.89))
                        .shadow(color: Color(red: 0.91, green: 0.45, blue: 0.12).opacity(0.20), radius: 12, y: 5)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(Color(red: 0.91, green: 0.45, blue: 0.12).opacity(0.22), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .disabled(
                store.isOptimizingRoute ||
                destination.trimmingCharacters(in: .whitespaces).isEmpty ||
                (dumpedBucket.isEmpty && rawBulkText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            )
        }
    }

    private func toggleInDumpBucket(_ spot: RecommendedPlace) {
        if let idx = dumpedBucket.firstIndex(where: { $0.name.caseInsensitiveCompare(spot.name) == .orderedSame }) {
            dumpedBucket.remove(at: idx)
        } else {
            dumpedBucket.append(spot)
        }
    }

    private func searchForDumpBucket() {
        let q = dumpSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        Task {
            dumpSearchResults = (try? await MapSearchService.shared.searchPlaces(
                query: q,
                cityHint: destination
            )) ?? []
        }
    }

    private func triggerDumpAndOptimize() {
        let cleanDest = destination.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanDest.isEmpty else { return }
        flightSchedule.arrivalTimeMinutesFromMidnight = Self.minutesFromMidnight(for: arrivalTimeDate)
        flightSchedule.departureTimeMinutesFromMidnight = Self.minutesFromMidnight(for: departureTimeDate)

        Task {
            var allPlaces = dumpedBucket
            let tokens = rawBulkText
                .components(separatedBy: CharacterSet(charactersIn: "\n,，、;"))
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }

            if !tokens.isEmpty {
                let resolvedFromPaste = await RouteOptimizerService.shared.batchResolvePlaces(
                    names: tokens,
                    city: cleanDest,
                    curatedPool: store.curatedAndDiscoveredPlaces
                )
                for p in resolvedFromPaste {
                    if !allPlaces.contains(where: { $0.name.caseInsensitiveCompare(p.name) == .orderedSame }) {
                        allPlaces.append(p)
                    }
                }
            }

            guard !allPlaces.isEmpty else { return }
            let created = await store.createAndOptimizeDumpedPlacesTrip(
                destination: cleanDest,
                days: days,
                flightSchedule: flightSchedule,
                places: allPlaces
            )
            createdOptimizedTrip = created
        }
    }

    private func collapsedPromptSummaryBar(result: AIResearchPlanResult) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("\(result.destination) · \(result.days) Days")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(WCTheme.obsidian)

                if let flight = result.flightInfo {
                    Text("✈️ Lands \(flight.formattedArrivalTime) (start \(flight.formattedDay1StartTime)) · Departs \(flight.formattedDepartureTime)")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(WCTheme.secondaryInk)
                } else {
                    Text("\(result.mustEatStops.count) Must-Eats · \(result.mustPlayStops.count) Must-Plays researched")
                        .font(.caption)
                        .foregroundStyle(WCTheme.secondaryInk)
                }
            }

            Spacer()

            Button {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                    isComposerCollapsed = false
                }
            } label: {
                Text("Edit Trip")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .padding(.horizontal, 14)
                    .frame(height: 36)
                    .background(WCTheme.obsidian, in: Capsule())
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
        }
        .padding(15)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 12, y: 4)
    }

    // MARK: - Live Progress Card

    private var liveResearchProgressCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                GlowingEmeraldOrb()
                VStack(alignment: .leading, spacing: 3) {
                    Text(store.researchStageMessage)
                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                        .foregroundStyle(WCTheme.obsidian)
                    Text("Geo-fenced strictly inside \(destination) · Aligned to your flight hours")
                        .font(.caption)
                        .foregroundStyle(WCTheme.secondaryInk)
                }
                Spacer()
                ProgressView()
            }
        }
        .padding(18)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.06), radius: 14, y: 5)
    }

    // MARK: - Interactive AI Research Result Dossier

    private func researchDossierSection(result: AIResearchPlanResult) -> some View {
        let filteredStops: [ItineraryStop] = {
            switch resultFilter {
            case .fullPlan: return result.stops
            case .mustEat: return result.mustEatStops
            case .mustPlay: return result.mustPlayStops
            }
        }()

        let mapStops = filteredStops.filter { $0.place.source != .flight }

        return VStack(alignment: .leading, spacing: 16) {
            // 1. Web Research Takeaway + Citations Card
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    GlowingEmeraldOrb()
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(result.aiEngineLabel ?? "AI Web Research Takeaway")
                                .font(.system(size: 12.5, weight: .black, design: .rounded))
                                .foregroundStyle(WCTheme.obsidian)
                            Spacer()
                            Text("\(result.destination) Only ✓")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(WCTheme.mintSticker.opacity(0.45), in: Capsule())
                                .foregroundStyle(WCTheme.obsidian)
                        }
                        Text(result.researchTakeaway)
                            .font(.system(size: 13))
                            .foregroundStyle(WCTheme.secondaryInk)
                    }
                }

                if !result.citations.isEmpty || !result.searchQueriesUsed.isEmpty {
                    Button {
                        withAnimation(.snappy) { showSourcesList.toggle() }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "globe")
                                .font(.caption2.weight(.bold))
                            Text(showSourcesList ? "Hide Web Sources" : "View Researched Web Sources (\(max(result.citations.count, result.searchQueriesUsed.count)))")
                                .font(.caption.weight(.bold))
                            Image(systemName: showSourcesList ? "chevron.up" : "chevron.down")
                                .font(.caption2.weight(.bold))
                        }
                        .foregroundStyle(WCTheme.obsidian)
                    }
                    .buttonStyle(.plain)
                }

                if showSourcesList {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(result.citations) { cite in
                            if let url = URL(string: cite.url) {
                                Button {
                                    activeCitationURL = InAppWebReaderSheet(url: url)
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: "doc.text.magnifyingglass")
                                            .font(.caption)
                                        Text(cite.title)
                                            .font(.caption.weight(.semibold))
                                            .lineLimit(1)
                                        Spacer()
                                        Text("Read In-App →")
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(WCTheme.secondaryInk)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                    .background(WCTheme.subtlePill, in: RoundedRectangle(cornerRadius: 10))
                                    .foregroundStyle(WCTheme.obsidian)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .padding(16)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.05), radius: 14, y: 5)

            // 2. Clean 3-Way Filter: Day-by-Day | Must-Eat | Must-Play
            HStack(spacing: 6) {
                ForEach(ResearchResultFilter.allCases) { tab in
                    let active = resultFilter == tab
                    let count: Int = {
                        switch tab {
                        case .fullPlan: return result.mustEatStops.count + result.mustPlayStops.count
                        case .mustEat: return result.mustEatStops.count
                        case .mustPlay: return result.mustPlayStops.count
                        }
                    }()
                    Button {
                        withAnimation(.snappy) { resultFilter = tab }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 11, weight: .bold))
                            Text("\(tab.rawValue) (\(count))")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(active ? WCTheme.obsidian : Color.white, in: Capsule())
                        .foregroundStyle(active ? .white : WCTheme.obsidian)
                    }
                    .buttonStyle(.plain)
                }
            }

            // 3. Embedded In-App Route Preview Map (Strictly local pins!)
            if !mapStops.isEmpty {
                Map {
                    let coords = mapStops.map(\.place.coordinate)
                    if coords.count > 1 {
                        MapPolyline(coordinates: coords)
                            .stroke(WCTheme.obsidian.opacity(0.75), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    }
                    ForEach(Array(mapStops.enumerated()), id: \.element.id) { idx, stop in
                        Annotation("", coordinate: stop.place.coordinate) {
                            Button {
                                selectedPlaceForDetail = stop.place
                            } label: {
                                ZStack(alignment: .topTrailing) {
                                    TravelPhotoView(urlString: stop.place.resolvedPhotoURL, category: stop.place.category)
                                        .frame(width: 44, height: 44)
                                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                                .strokeBorder(Color.white, lineWidth: 2.5)
                                        )
                                        .shadow(radius: 4)

                                    Text("\(idx + 1)")
                                        .font(.system(size: 9.5, weight: .black))
                                        .foregroundStyle(.white)
                                        .frame(width: 17, height: 17)
                                        .background(WCTheme.obsidian, in: Circle())
                                        .offset(x: 5, y: -5)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(height: 185)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(Color.white, lineWidth: 3)
                )
            }

            // 4. Suggested Eat & Play Cards (With Flight Arrival & Departure Milestones!)
            if resultFilter == .fullPlan {
                ForEach(1...max(1, result.days), id: \.self) { day in
                    let dayStops = result.stops.filter { $0.dayNumber == day }
                    if !dayStops.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Day \(day)")
                                .font(.system(size: 18, weight: .black, design: .rounded))
                                .foregroundStyle(WCTheme.obsidian)
                                .padding(.horizontal, 4)

                            ForEach(dayStops) { stop in
                                if stop.place.source == .flight {
                                    FlightMilestoneBannerCard(stop: stop, isArrival: day == 1 && stop.id == dayStops.first?.id)
                                } else {
                                    ResearchedSuggestionCard(
                                        stop: stop,
                                        canSwap: !result.backupSuggestions.isEmpty,
                                        onTapDetail: { selectedPlaceForDetail = stop.place },
                                        onSwap: { store.swapStopInResearchResult(stopID: stop.id) },
                                        onRemove: { store.removeStopInResearchResult(stopID: stop.id) }
                                    )
                                }
                            }
                        }
                    }
                }
            } else {
                ForEach(filteredStops) { stop in
                    ResearchedSuggestionCard(
                        stop: stop,
                        canSwap: !result.backupSuggestions.isEmpty,
                        onTapDetail: { selectedPlaceForDetail = stop.place },
                        onSwap: { store.swapStopInResearchResult(stopID: stop.id) },
                        onRemove: { store.removeStopInResearchResult(stopID: stop.id) }
                    )
                }
            }

            // 5. Single Clean CTA: Save & Open Funliday-Style Itinerary!
            Button {
                let saved = store.saveResearchResultAsTrip(result)
                createdOptimizedTrip = saved
            } label: {
                HStack(spacing: 8) {
                    Text("Save & Open Itinerary")
                        .font(.system(size: 15.5, weight: .bold, design: .rounded))
                    Image(systemName: "arrow.right")
                        .font(.system(size: 13, weight: .black))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(WCTheme.obsidian, in: Capsule())
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.16), radius: 12, y: 5)
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
    }

    private func performFlightLookup(isArrival: Bool) {
        let code = isArrival ? flightSchedule.arrivalFlightNumber : flightSchedule.departureFlightNumber
        Task {
            if isArrival {
                isLookingUpArrivalFlight = true
            } else {
                isLookingUpDepartureFlight = true
            }
            defer {
                if isArrival {
                    isLookingUpArrivalFlight = false
                } else {
                    isLookingUpDepartureFlight = false
                }
            }

            do {
                let info = try await store.lookupFlightSchedule(code: code)
                withAnimation(.snappy) {
                    if isArrival {
                        flightSchedule.arrivalFlightNumber = info.flightIATA
                        flightSchedule.arrivalLookupInfo = info
                        flightSchedule.arrivalTimeMinutesFromMidnight = info.arrivalMinutes
                        arrivalTimeDate = Self.dateFromMinutes(info.arrivalMinutes)

                        // Auto-sync destination city if outbound flight lands in a travel city!
                        if !info.destinationCity.isEmpty && info.destinationIATA != "HKG" {
                            destination = info.destinationCity
                        }

                        // If outbound flight has a natural return pair (e.g. CX504 -> CX505), auto-fill return too!
                        if let pair = info.suggestedPairFlight, pair != flightSchedule.departureFlightNumber {
                            flightSchedule.departureFlightNumber = pair
                            Task { performFlightLookup(isArrival: false) }
                        }
                        store.showToast("✈️ \(info.flightIATA): Lands \(info.formattedArrival) in \(info.destinationCity)")
                    } else {
                        flightSchedule.departureFlightNumber = info.flightIATA
                        flightSchedule.departureLookupInfo = info
                        flightSchedule.departureTimeMinutesFromMidnight = info.departureMinutes
                        departureTimeDate = Self.dateFromMinutes(info.departureMinutes)
                        store.showToast("🛫 \(info.flightIATA): Departs \(info.formattedDeparture) (\(info.routeBadge))")
                    }
                }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func triggerResearch() {
        let cleanDest = destination.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanDest.isEmpty else { return }
        flightSchedule.arrivalTimeMinutesFromMidnight = Self.minutesFromMidnight(for: arrivalTimeDate)
        flightSchedule.departureTimeMinutesFromMidnight = Self.minutesFromMidnight(for: departureTimeDate)
        errorMessage = nil

        Task {
            do {
                try await store.runAITripResearch(
                    destination: cleanDest,
                    days: days,
                    flightSchedule: flightSchedule,
                    selectedVibes: Array(selectedVibes),
                    extraPrompt: extraPrompt
                )
                withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                    isComposerCollapsed = true
                    resultFilter = .fullPlan
                }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

// MARK: - Flight Boarding-Pass Milestone Strip

struct FlightMilestoneBannerCard: View {
    let stop: ItineraryStop
    let isArrival: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: isArrival ? "airplane.arrival" : "airplane.departure")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(WCTheme.obsidian, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(stop.place.name)
                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                        .foregroundStyle(WCTheme.obsidian)
                    Spacer()
                    Text(stop.startTime)
                        .font(.system(size: 11.5, weight: .heavy, design: .monospaced))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(WCTheme.subtlePill, in: Capsule())
                        .foregroundStyle(WCTheme.obsidian)
                }

                Text(stop.customNotes)
                    .font(.system(size: 12))
                    .foregroundStyle(WCTheme.secondaryInk)
                    .lineLimit(2)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.white.opacity(0.92))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(WCTheme.obsidian.opacity(0.14), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                )
        )
    }
}

// MARK: - Researched Eat / Play Suggestion Card

struct ResearchedSuggestionCard: View {
    let stop: ItineraryStop
    let canSwap: Bool
    let onTapDetail: () -> Void
    let onSwap: () -> Void
    let onRemove: () -> Void

    private var isEatSpot: Bool {
        stop.place.category == .food || stop.place.category == .cafeShopping
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                TravelPhotoView(urlString: stop.place.resolvedPhotoURL, category: stop.place.category)
                    .frame(width: 84, height: 84)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Text(isEatSpot ? "MUST-EAT" : "MUST-PLAY")
                            .font(.system(size: 9.5, weight: .black, design: .rounded))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(
                                isEatSpot ? Color.orange.opacity(0.18) : WCTheme.mintSticker.opacity(0.45),
                                in: Capsule()
                            )
                            .foregroundStyle(isEatSpot ? Color(red: 0.72, green: 0.31, blue: 0.05) : WCTheme.obsidian)

                        Text("Day \(stop.dayNumber) · \(stop.startTime)")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(WCTheme.secondaryInk)

                        Spacer()

                        Text("★ \(String(format: "%.1f", stop.place.rating))")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(WCTheme.obsidian)
                    }

                    Text(stop.place.name)
                        .font(.system(size: 16.5, weight: .bold, design: .rounded))
                        .foregroundStyle(WCTheme.obsidian)
                        .lineLimit(1)

                    Text(stop.place.summary)
                        .font(.system(size: 12.5))
                        .foregroundStyle(WCTheme.secondaryInk)
                        .lineLimit(2)
                }
            }

            HStack(spacing: 8) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(.orange)
                Text(stop.customNotes.isEmpty ? stop.place.insiderTip : stop.customNotes)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(WCTheme.obsidian.opacity(0.82))
                    .lineLimit(1)

                Spacer(minLength: 4)

                if canSwap {
                    Button(action: onSwap) {
                        Label("Swap", systemImage: "arrow.triangle.2.circlepath")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(WCTheme.subtlePill, in: Capsule())
                            .foregroundStyle(WCTheme.obsidian)
                    }
                    .buttonStyle(.plain)
                }

                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(WCTheme.secondaryInk)
                        .frame(width: 24, height: 24)
                        .background(WCTheme.subtlePill, in: Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(13)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.05), radius: 12, y: 4)
        )
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .onTapGesture(perform: onTapDetail)
    }
}
