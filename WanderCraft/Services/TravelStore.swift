import Foundation
import Observation
import SwiftUI

@MainActor
@Observable
final class TravelStore {
    var curatedAndDiscoveredPlaces: [RecommendedPlace] = []
    var liveMapResults: [RecommendedPlace] = []
    var savedPlaceIDs: Set<UUID> = []
    var trips: [Trip] = []
    var preferences: UserPreferences = UserPreferences()
    var apiKey: String = ""
    var flightAPIKey: String = ""

    // Native Zero-Cost Sign in with Google (OAuth 2.0 + PKCE)
    var currentUser: GoogleUserProfile? = nil
    var googleClientID: String = ""
    var isSigningIn: Bool = false

    // UI navigation & toast feedback
    var selectedTab: Int = 0
    var pendingOpenedTripID: UUID? = nil
    var pendingWidgetFocusDay: Int? = nil
    var pendingWidgetFocusStopID: UUID? = nil
    var pinnedWidgetTripID: UUID? = nil
    var activeToast: String? = nil
    var isSearchingMap: Bool = false
    var isGeneratingAI: Bool = false
    var isOptimizingRoute: Bool = false
    var researchStageMessage: String = "Searching online guides..."
    var activeResearchResult: AIResearchPlanResult? = nil

    private let docsDir: URL
    private let placesFileURL: URL
    private let tripsFileURL: URL
    private let savedIDsKey = "wandercraft.savedPlaceIDs"
    private let prefsKey = "wandercraft.preferences"
    private let apiKeyStorageKey = "wandercraft.ai.apiKey"
    private let flightAPIKeyStorageKey = "wandercraft.flight.apiKey"
    private let googleUserStorageKey = "wandercraft.auth.googleUser"
    private let googleClientIDStorageKey = "wandercraft.auth.googleClientID"
    private let pinnedWidgetTripKey = "wandercraft.widget.pinnedTripID"

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.docsDir = docs
        self.placesFileURL = docs.appendingPathComponent("wandercraft_places_v3.json")
        self.tripsFileURL = docs.appendingPathComponent("wandercraft_trips_v3.json")
        loadAll()
    }

    var isSignedIn: Bool {
        currentUser != nil
    }

    var effectiveGoogleClientID: String {
        let custom = googleClientID.trimmingCharacters(in: .whitespacesAndNewlines)
        return custom.isEmpty ? GoogleAuthService.builtInClientID : custom
    }

    var hasGoogleClientID: Bool {
        !effectiveGoogleClientID.isEmpty
    }

    private var activeTripsFileURL: URL {
        if let user = currentUser {
            let safeID = user.id.replacingOccurrences(of: "/", with: "_")
            return docsDir.appendingPathComponent("wandercraft_trips_v3_\(safeID).json")
        }
        return tripsFileURL
    }

    private var activeSavedIDsKey: String {
        if let user = currentUser {
            return "\(savedIDsKey).\(user.id)"
        }
        return savedIDsKey
    }

    // MARK: - Sign in with Google ($0 Free OAuth 2.0 + PKCE)

    func signInWithGoogle() async throws {
        isSigningIn = true
        defer { isSigningIn = false }

        // Preserve any guest/current work first
        let previousTrips = trips
        let previousSavedIDs = savedPlaceIDs
        saveTrips()
        saveSavedIDs()
        savePreferencesAndKey()

        let profile = try await GoogleAuthService.shared.signInWithGoogle(rawClientID: effectiveGoogleClientID)
        currentUser = profile
        saveGoogleUser()

        // Load or merge existing trips into this Google Account's dedicated profile file
        let accountURL = activeTripsFileURL
        if let data = try? Data(contentsOf: accountURL),
           var accountTrips = try? JSONDecoder().decode([Trip].self, from: data) {
            for guestTrip in previousTrips where !accountTrips.contains(where: { $0.id == guestTrip.id }) {
                accountTrips.append(guestTrip)
            }
            self.trips = accountTrips
        } else {
            self.trips = previousTrips
        }
        saveTrips()

        if let accountSavedStrings = UserDefaults.standard.stringArray(forKey: activeSavedIDsKey) {
            let accountSet = Set(accountSavedStrings.compactMap(UUID.init(uuidString:)))
            self.savedPlaceIDs = accountSet.union(previousSavedIDs)
        } else {
            self.savedPlaceIDs = previousSavedIDs
        }
        saveSavedIDs()

        showToast("Welcome, \(profile.name)!")
    }

    func signOutGoogle() {
        saveTrips()
        saveSavedIDs()
        currentUser = nil
        UserDefaults.standard.removeObject(forKey: googleUserStorageKey)

        if let data = try? Data(contentsOf: tripsFileURL),
           let decoded = try? JSONDecoder().decode([Trip].self, from: data) {
            self.trips = decoded
        } else {
            self.trips = CuratedPlacesData.starterTrips()
        }

        if let savedStrings = UserDefaults.standard.stringArray(forKey: savedIDsKey) {
            self.savedPlaceIDs = Set(savedStrings.compactMap(UUID.init(uuidString:)))
        } else {
            self.savedPlaceIDs = []
        }

        showToast("Signed out of Google Account")
        refreshWidgetSnapshot()
    }

    var hasAPIKey: Bool {
        !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var isRealLLMActive: Bool {
        if hasAPIKey && preferences.aiProvider != .appleIntelligence {
            return true
        }
        return AITravelService.isAppleIntelligenceAvailable
    }

    var activeAIBadgeTitle: String {
        if hasAPIKey && preferences.aiProvider != .appleIntelligence {
            switch preferences.aiProvider {
            case .openRouter: return "OpenRouter AI"
            case .gemini: return "Gemini Live"
            case .openAI: return "Cloud AI"
            case .appleIntelligence: break
            }
        }
        if AITravelService.isAppleIntelligenceAvailable {
            return "Apple AI Live"
        }
        return "Maps + Wiki"
    }

    var hasFlightAPIKey: Bool {
        !flightAPIKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func lookupFlightSchedule(code: String) async throws -> FlightLookupInfo {
        try await FlightLookupService.shared.lookupFlight(
            rawCode: code,
            flightAPIKey: flightAPIKey,
            geminiAPIKey: apiKey,
            preferences: preferences
        )
    }

    var allKnownCities: [String] {
        var ordered = CuratedPlacesData.featuredCities
        for place in curatedAndDiscoveredPlaces {
            if !ordered.contains(where: { $0.caseInsensitiveCompare(place.city) == .orderedSame }) {
                ordered.append(place.city)
            }
        }
        return ordered
    }

    var savedPlaces: [RecommendedPlace] {
        let combined = curatedAndDiscoveredPlaces + liveMapResults
        var seen = Set<UUID>()
        return combined.filter { place in
            guard savedPlaceIDs.contains(place.id), !seen.contains(place.id) else { return false }
            seen.insert(place.id)
            return true
        }
    }

    // MARK: - Personalized Recommendation Match %

    func personalizedScore(for place: RecommendedPlace) -> Int {
        var score = place.baseMatchScore
        if preferences.favoriteCategories.contains(place.category) {
            score += 3
        } else {
            score -= 2
        }
        if place.priceLevel == preferences.preferredBudget {
            score += 1
        }
        return min(99, max(78, score))
    }

    // MARK: - Friends Co-Editing, Invite Codes, & Split Expenses (v0.8.0)

    var activeActorDisplayName: String {
        if let name = currentUser?.name, !name.isEmpty {
            return name
        }
        return "Me"
    }

    func ensureOwnerBuddy(in tripID: UUID) {
        guard let idx = trips.firstIndex(where: { $0.id == tripID }) else { return }
        if trips[idx].buddies.isEmpty {
            let owner = TripBuddy(
                name: currentUser?.name ?? "Me",
                email: currentUser?.email ?? "",
                avatarURL: currentUser?.pictureURL,
                colorHex: "obsidian",
                isOwner: true
            )
            trips[idx].buddies.append(owner)
            saveTrips(changedTripID: tripID)
        } else if let user = currentUser,
                  let ownerIdx = trips[idx].buddies.firstIndex(where: { $0.isOwner && ($0.name == "Me" || $0.email == user.email) }) {
            trips[idx].buddies[ownerIdx].name = user.name
            trips[idx].buddies[ownerIdx].email = user.email
            trips[idx].buddies[ownerIdx].avatarURL = user.pictureURL
            saveTrips(changedTripID: tripID)
        }
    }

    @discardableResult
    func prepareTripForSharing(_ tripID: UUID) async -> String {
        ensureOwnerBuddy(in: tripID)
        guard let idx = trips.firstIndex(where: { $0.id == tripID }) else { return "" }
        if trips[idx].inviteCode == nil || trips[idx].inviteCode?.isEmpty == true {
            trips[idx].inviteCode = TripCloudSyncService.shared.generateInviteCode()
        }
        trips[idx].isCloudShared = true
        let code = trips[idx].inviteCode ?? ""
        saveTrips(changedTripID: tripID)
        let ok = await TripCloudSyncService.shared.pushSharedTrip(trips[idx], updatedBy: activeActorDisplayName)
        if ok, let latestIdx = trips.firstIndex(where: { $0.id == tripID }) {
            trips[latestIdx].lastSyncedAt = Date()
            saveTripsLocallyOnly()
        }
        return code
    }

    func addBuddy(to tripID: UUID, name: String, email: String, colorHex: String) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }
        ensureOwnerBuddy(in: tripID)
        guard let idx = trips.firstIndex(where: { $0.id == tripID }) else { return }

        if trips[idx].buddies.contains(where: { $0.name.caseInsensitiveCompare(trimmedName) == .orderedSame }) {
            showToast("\(trimmedName) is already in this trip")
            return
        }

        let buddy = TripBuddy(
            name: trimmedName,
            email: email.trimmingCharacters(in: .whitespacesAndNewlines),
            colorHex: colorHex,
            isOwner: false
        )
        trips[idx].buddies.append(buddy)
        saveTrips(changedTripID: tripID)
        showToast("Added \(trimmedName) to trip!")
    }

    func removeBuddy(from tripID: UUID, buddyID: UUID) {
        guard let idx = trips.firstIndex(where: { $0.id == tripID }) else { return }
        guard let bIdx = trips[idx].buddies.firstIndex(where: { $0.id == buddyID }),
              !trips[idx].buddies[bIdx].isOwner else { return }
        let removedName = trips[idx].buddies[bIdx].name
        trips[idx].buddies.remove(at: bIdx)
        saveTrips(changedTripID: tripID)
        showToast("Removed \(removedName)")
    }

    func updateTripCurrency(in tripID: UUID, symbol: String) {
        guard let idx = trips.firstIndex(where: { $0.id == tripID }) else { return }
        trips[idx].currencySymbol = symbol
        saveTrips(changedTripID: tripID)
    }

    func addExpense(
        to tripID: UUID,
        title: String,
        amount: Double,
        category: ExpenseCategory,
        paidByBuddyID: UUID,
        participantBuddyIDs: [UUID],
        dayNumber: Int?
    ) {
        guard amount > 0, let idx = trips.firstIndex(where: { $0.id == tripID }) else { return }
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let exp = TripExpense(
            title: cleanTitle.isEmpty ? category.rawValue : cleanTitle,
            amount: amount,
            category: category,
            paidByBuddyID: paidByBuddyID,
            participantBuddyIDs: participantBuddyIDs,
            dayNumber: dayNumber
        )
        trips[idx].expenses.insert(exp, at: 0)
        saveTrips(changedTripID: tripID)
        showToast("Logged \(trips[idx].currencySymbol)\(Int(amount)) · \(exp.title)")
    }

    func deleteExpense(in tripID: UUID, expenseID: UUID) {
        guard let idx = trips.firstIndex(where: { $0.id == tripID }) else { return }
        trips[idx].expenses.removeAll { $0.id == expenseID }
        saveTrips(changedTripID: tripID)
    }

    func importEstimatedStopsAsExpenses(in tripID: UUID) {
        ensureOwnerBuddy(in: tripID)
        guard let idx = trips.firstIndex(where: { $0.id == tripID }),
              let payerID = trips[idx].buddies.first?.id else { return }
        let allBuddyIDs = trips[idx].buddies.map(\.id)
        let headcount = Double(max(1, allBuddyIDs.count))

        var addedCount = 0
        for stop in trips[idx].stops where stop.place.source != .flight && stop.estimatedCost > 0 {
            let alreadyExists = trips[idx].expenses.contains {
                $0.title.caseInsensitiveCompare(stop.place.name) == .orderedSame
            }
            if !alreadyExists {
                let cat: ExpenseCategory = {
                    switch stop.place.category {
                    case .food, .cafeShopping: return .food
                    case .culture, .photoSpot, .hiddenGem, .nature: return .activities
                    }
                }()
                let groupAmount = stop.estimatedCost * headcount
                trips[idx].expenses.append(
                    TripExpense(
                        title: stop.place.name,
                        amount: groupAmount,
                        category: cat,
                        paidByBuddyID: payerID,
                        participantBuddyIDs: allBuddyIDs,
                        dayNumber: stop.dayNumber
                    )
                )
                addedCount += 1
            }
        }
        if addedCount > 0 {
            saveTrips(changedTripID: tripID)
            showToast("Imported \(addedCount) stop estimates into Split Expenses!")
        } else {
            showToast("All stop estimates are already imported")
        }
    }

    @discardableResult
    func joinSharedTrip(rawInput: String, customJoinerName: String? = nil) async throws -> Trip {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TripJoinError.emptyInput }

        let parsed = TripCloudSyncService.shared.parseJoinInput(trimmed)
        guard parsed.inviteCode != nil || parsed.embeddedTrip != nil else {
            throw TripJoinError.invalidCodeOrLink
        }

        var resolvedTrip: Trip? = nil
        if let code = parsed.inviteCode,
           let cloudSnap = await TripCloudSyncService.shared.pullSharedTrip(inviteCode: code) {
            resolvedTrip = cloudSnap.trip
        }
        if resolvedTrip == nil, let embedded = parsed.embeddedTrip {
            resolvedTrip = embedded
        }

        guard var joinedTrip = resolvedTrip else {
            throw TripJoinError.tripNotFoundOnCloud(parsed.inviteCode ?? trimmed)
        }

        if let code = parsed.inviteCode {
            joinedTrip.inviteCode = code
        }
        joinedTrip.isCloudShared = true

        // Automatically add current user / joiner to the buddies list if not already present
        let joinerName = (customJoinerName?.trimmingCharacters(in: .whitespacesAndNewlines)).flatMap { $0.isEmpty ? nil : $0 }
            ?? currentUser?.name
            ?? "Travel Buddy"
        let joinerEmail = currentUser?.email ?? ""

        let alreadyMember = joinedTrip.buddies.contains { buddy in
            (!joinerEmail.isEmpty && buddy.email.caseInsensitiveCompare(joinerEmail) == .orderedSame) ||
            buddy.name.caseInsensitiveCompare(joinerName) == .orderedSame
        }

        if !alreadyMember {
            let palette = ["sky", "mint", "coral", "lavender", "amber"]
            let pickedColor = palette[joinedTrip.buddies.count % palette.count]
            joinedTrip.buddies.append(
                TripBuddy(
                    name: joinerName,
                    email: joinerEmail,
                    avatarURL: currentUser?.pictureURL,
                    colorHex: pickedColor,
                    isOwner: false
                )
            )
            joinedTrip.syncRevision += 1
            joinedTrip.lastUpdatedBy = joinerName
        }

        if let existingIdx = trips.firstIndex(where: {
            $0.id == joinedTrip.id ||
            ($0.inviteCode != nil && $0.inviteCode == joinedTrip.inviteCode)
        }) {
            trips[existingIdx] = joinedTrip
        } else {
            trips.insert(joinedTrip, at: 0)
        }

        saveTripsLocallyOnly()
        _ = await TripCloudSyncService.shared.pushSharedTrip(joinedTrip, updatedBy: joinerName)

        selectedTab = 1
        pendingOpenedTripID = joinedTrip.id
        showToast("Joined \"\(joinedTrip.title)\" with \(joinedTrip.buddies.count) travelers!")
        return joinedTrip
    }

    func syncSharedTripNow(_ tripID: UUID, silent: Bool = true) async {
        guard let idx = trips.firstIndex(where: { $0.id == tripID }),
              trips[idx].isCloudShared,
              let code = trips[idx].inviteCode else { return }

        let localRev = trips[idx].syncRevision
        if let remote = await TripCloudSyncService.shared.pullSharedTrip(inviteCode: code) {
            guard let latestIdx = trips.firstIndex(where: { $0.id == tripID }) else { return }
            if remote.revision > trips[latestIdx].syncRevision {
                var updated = remote.trip
                updated.lastSyncedAt = Date()
                trips[latestIdx] = updated
                saveTripsLocallyOnly()
                showToast("🔄 Synced live update from \(remote.updatedBy)")
            } else if localRev > remote.revision {
                let ok = await TripCloudSyncService.shared.pushSharedTrip(trips[latestIdx], updatedBy: activeActorDisplayName)
                if ok, let afterIdx = trips.firstIndex(where: { $0.id == tripID }) {
                    trips[afterIdx].lastSyncedAt = Date()
                    saveTripsLocallyOnly()
                }
                if !silent { showToast("☁️ Synced latest edits to cloud") }
            } else {
                trips[latestIdx].lastSyncedAt = Date()
                saveTripsLocallyOnly()
                if !silent { showToast("✓ Up to date with all friends") }
            }
        } else {
            // Cloud doc doesn't exist yet -> push initial snapshot
            let ok = await TripCloudSyncService.shared.pushSharedTrip(trips[idx], updatedBy: activeActorDisplayName)
            if ok, let latestIdx = trips.firstIndex(where: { $0.id == tripID }) {
                trips[latestIdx].lastSyncedAt = Date()
                saveTripsLocallyOnly()
                if !silent { showToast("☁️ Published trip to live cloud!") }
            } else if !silent {
                showToast("Saved locally · Share Invite Link for instant sync!")
            }
        }
    }

    func handleIncomingURL(_ url: URL) {
        guard url.scheme?.lowercased() == "wandercraft" else { return }
        if url.host?.lowercased() == "widget" {
            let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
            if let tripIDStr = comps?.queryItems?.first(where: { $0.name == "tripID" })?.value,
               let uuid = UUID(uuidString: tripIDStr),
               trips.contains(where: { $0.id == uuid }) {
                if let dayStr = comps?.queryItems?.first(where: { $0.name == "day" })?.value,
                   let dayVal = Int(dayStr) {
                    pendingWidgetFocusDay = dayVal
                }
                if let stopStr = comps?.queryItems?.first(where: { $0.name == "stopID" })?.value,
                   let sUUID = UUID(uuidString: stopStr) {
                    pendingWidgetFocusStopID = sUUID
                }
                selectedTab = 1
                pendingOpenedTripID = uuid
            } else if let firstTrip = trips.first {
                selectedTab = 1
                pendingOpenedTripID = firstTrip.id
            }
            return
        }

        Task {
            do {
                _ = try await joinSharedTrip(rawInput: url.absoluteString)
            } catch {
                showToast(error.localizedDescription)
            }
        }
    }

    // MARK: - Bookmarks

    func isSaved(_ place: RecommendedPlace) -> Bool {
        savedPlaceIDs.contains(place.id)
    }

    func toggleSaved(_ place: RecommendedPlace) {
        if savedPlaceIDs.contains(place.id) {
            savedPlaceIDs.remove(place.id)
            showToast("Removed from Saved")
        } else {
            if !curatedAndDiscoveredPlaces.contains(where: { $0.id == place.id }) {
                curatedAndDiscoveredPlaces.insert(place, at: 0)
                savePlaces()
            }
            savedPlaceIDs.insert(place.id)
            showToast("Saved \(place.name)")
        }
        saveSavedIDs()
    }

    // MARK: - Trip & Itinerary Customization

    @discardableResult
    func createTrip(
        title: String,
        destinationCity: String,
        startDate: Date,
        totalDays: Int,
        notes: String,
        autoPopulateCurated: Bool
    ) -> Trip {
        var initialStops: [ItineraryStop] = []
        if autoPopulateCurated {
            let matching = curatedAndDiscoveredPlaces
                .filter { $0.city.caseInsensitiveCompare(destinationCity) == .orderedSame }
                .sorted { personalizedScore(for: $0) > personalizedScore(for: $1) }

            let perDay = preferences.pace == .relaxed ? 2 : (preferences.pace == .balanced ? 3 : 4)
            let defaultTimes = ["10:00 AM", "01:00 PM", "04:30 PM", "07:30 PM"]

            for (idx, place) in matching.prefix(totalDays * perDay).enumerated() {
                let day = (idx / perDay) + 1
                let slot = defaultTimes[idx % defaultTimes.count]
                initialStops.append(
                    ItineraryStop(
                        place: place,
                        dayNumber: day,
                        startTime: slot,
                        customNotes: place.insiderTip,
                        estimatedCost: estimatedCost(for: place.priceLevel),
                        isMustVisit: personalizedScore(for: place) >= 96
                    )
                )
            }
        }

        let newTrip = Trip(
            title: title.isEmpty ? "\(destinationCity) Adventure" : title,
            destinationCity: destinationCity,
            startDate: startDate,
            totalDays: max(1, totalDays),
            coverSymbol: "airplane.departure",
            coverThemeHex: "teal",
            notes: notes,
            stops: initialStops
        )
        trips.insert(newTrip, at: 0)
        saveTrips()
        showToast("Created \"\(newTrip.title)\"")
        return newTrip
    }

    func deleteTrip(_ trip: Trip) {
        trips.removeAll { $0.id == trip.id }
        saveTrips()
    }

    func addDay(to tripID: UUID) {
        guard let idx = trips.firstIndex(where: { $0.id == tripID }) else { return }
        trips[idx].totalDays += 1
        saveTrips()
        showToast("Added Day \(trips[idx].totalDays)")
    }

    func addPlaceToTrip(
        place: RecommendedPlace,
        tripID: UUID,
        dayNumber: Int,
        startTime: String,
        notes: String,
        estimatedCost: Double,
        isMustVisit: Bool
    ) {
        guard let idx = trips.firstIndex(where: { $0.id == tripID }) else { return }
        if !curatedAndDiscoveredPlaces.contains(where: { $0.id == place.id }) {
            curatedAndDiscoveredPlaces.insert(place, at: 0)
            savePlaces()
        }
        let stop = ItineraryStop(
            place: place,
            dayNumber: dayNumber,
            startTime: startTime,
            stayDurationMinutes: place.suggestedDurationMinutes,
            customNotes: notes.isEmpty ? place.insiderTip : notes,
            estimatedCost: estimatedCost,
            isMustVisit: isMustVisit
        )
        trips[idx].stops.append(stop)
        saveTrips()
        showToast("Added to \(trips[idx].title) · Day \(dayNumber)")
        Task {
            await refreshDayTimings(in: tripID, day: dayNumber)
        }
    }

    func isPlaceInAnyTrip(_ place: RecommendedPlace) -> Bool {
        trips.contains { trip in
            trip.stops.contains { $0.place.name == place.name && $0.place.city == place.city }
        }
    }

    func updateStop(in tripID: UUID, updatedStop: ItineraryStop) {
        guard let tIdx = trips.firstIndex(where: { $0.id == tripID }),
              let sIdx = trips[tIdx].stops.firstIndex(where: { $0.id == updatedStop.id }) else { return }
        let oldDay = trips[tIdx].stops[sIdx].dayNumber
        trips[tIdx].stops[sIdx] = updatedStop
        saveTrips()
        Task {
            await refreshDayTimings(in: tripID, day: updatedStop.dayNumber)
            if oldDay != updatedStop.dayNumber {
                await refreshDayTimings(in: tripID, day: oldDay)
            }
        }
    }

    func toggleStopCompleted(in tripID: UUID, stopID: UUID) {
        guard let tIdx = trips.firstIndex(where: { $0.id == tripID }),
              let sIdx = trips[tIdx].stops.firstIndex(where: { $0.id == stopID }) else { return }
        trips[tIdx].stops[sIdx].isCompleted.toggle()
        let isDone = trips[tIdx].stops[sIdx].isCompleted
        let placeName = trips[tIdx].stops[sIdx].place.name
        saveTrips(changedTripID: tripID)
        showToast(isDone ? "✓ Checked off \(placeName) · Widget updated!" : "Unchecked \(placeName)")
    }

    // MARK: - iPhone Home & Lock Screen Next-Stop Widget Sync (v0.9.0)

    func isPinnedToWidget(_ tripID: UUID) -> Bool {
        if let pinned = pinnedWidgetTripID, trips.contains(where: { $0.id == pinned }) {
            return pinned == tripID
        }
        return trips.first?.id == tripID
    }

    func pinTripToWidget(_ tripID: UUID) {
        pinnedWidgetTripID = tripID
        UserDefaults.standard.set(tripID.uuidString, forKey: pinnedWidgetTripKey)
        refreshWidgetSnapshot()
        if let trip = trips.first(where: { $0.id == tripID }) {
            showToast("📱 Showing \"\(trip.title)\" on iPhone Widget!")
        }
    }

    func refreshWidgetSnapshot() {
        let targetTrip: Trip? = {
            if let pinned = pinnedWidgetTripID,
               let match = trips.first(where: { $0.id == pinned }) {
                return match
            }
            return trips.first
        }()

        guard let trip = targetTrip else { return }

        var builtItems: [WidgetStopItem] = []
        for day in 1...max(1, trip.totalDays) {
            let dayStops = trip.stops(forDay: day).filter { $0.place.source != .flight }
            let dateStr = trip.formattedDate(forDay: day)
            for (idx, stop) in dayStops.enumerated() {
                let endMins: Int? = {
                    if let parsedEnd = WidgetBridgeStore.parseMinutesFromMidnight(stop.endTime) {
                        return parsedEnd
                    }
                    if let parsedStart = WidgetBridgeStore.parseMinutesFromMidnight(stop.startTime) {
                        return min(1439, parsedStart + stop.effectiveStayMinutes)
                    }
                    return nil
                }()

                builtItems.append(
                    WidgetStopItem(
                        id: stop.id.uuidString,
                        orderNumber: idx + 1,
                        dayNumber: day,
                        dateLabel: dateStr,
                        name: stop.place.name,
                        categoryName: stop.place.category.rawValue,
                        categoryIcon: stop.place.category.icon,
                        neighborhood: stop.place.neighborhood,
                        startTime: stop.startTime,
                        endTime: stop.endTime,
                        stayDurationLabel: stop.formattedStayDuration,
                        travelMinutesToNext: stop.travelMinutesToNext,
                        insiderTip: stop.customNotes.isEmpty ? stop.place.insiderTip : stop.customNotes,
                        isCompleted: stop.isCompleted,
                        endMinutesFromMidnight: endMins
                    )
                )
            }
        }

        let activeDay = builtItems.first(where: { !$0.isCompleted })?.dayNumber ?? 1
        let snapshot = WidgetTripSnapshot(
            tripID: trip.id.uuidString,
            tripTitle: trip.title,
            destinationCity: trip.destinationCity,
            totalDays: trip.totalDays,
            activeDay: activeDay,
            updatedAt: Date(),
            upcomingStops: builtItems
        )
        WidgetBridgeStore.publishSnapshot(snapshot)
    }

    func deleteStop(in tripID: UUID, stopID: UUID) {
        guard let tIdx = trips.firstIndex(where: { $0.id == tripID }) else { return }
        trips[tIdx].stops.removeAll { $0.id == stopID }
        saveTrips()
    }

    func moveStops(in tripID: UUID, day: Int, from source: IndexSet, to destination: Int) {
        guard let tIdx = trips.firstIndex(where: { $0.id == tripID }) else { return }
        var dayStops = trips[tIdx].stops.filter { $0.dayNumber == day }
        let otherStops = trips[tIdx].stops.filter { $0.dayNumber != day }
        dayStops.move(fromOffsets: source, toOffset: destination)
        trips[tIdx].stops = otherStops + dayStops
        saveTrips()
        Task {
            await refreshDayTimings(in: tripID, day: day)
        }
    }

    /// Funliday-style Stay Duration (`逗留時間`) adjustment that ripples downstream arrival/departure times!
    func adjustStopStayDuration(in tripID: UUID, stopID: UUID, deltaMinutes: Int) {
        guard let tIdx = trips.firstIndex(where: { $0.id == tripID }),
              let sIdx = trips[tIdx].stops.firstIndex(where: { $0.id == stopID }) else { return }
        let current = trips[tIdx].stops[sIdx].effectiveStayMinutes
        let updatedStay = max(15, min(360, current + deltaMinutes))
        trips[tIdx].stops[sIdx].stayDurationMinutes = updatedStay
        let day = trips[tIdx].stops[sIdx].dayNumber
        saveTrips()
        Task {
            await refreshDayTimings(in: tripID, day: day)
        }
    }

    func refreshDayTimings(in tripID: UUID, day: Int) async {
        guard let tIdx = trips.firstIndex(where: { $0.id == tripID }) else { return }
        let trip = trips[tIdx]
        let dayStops = trip.stops.filter { $0.dayNumber == day }
        guard !dayStops.isEmpty else { return }

        let startMin = RouteOptimizerService.shared.dayStartMinutes(
            day: day,
            totalDays: trip.totalDays,
            flight: trip.flightSchedule
        )
        let timed = await RouteOptimizerService.shared.recalculateDayTimings(
            stops: dayStops,
            dayStartMinutes: startMin
        )
        guard let latestIdx = trips.firstIndex(where: { $0.id == tripID }) else { return }
        let otherStops = trips[latestIdx].stops.filter { $0.dayNumber != day }
        trips[latestIdx].stops = otherStops + timed.stops
        saveTrips()
    }

    /// 1-Tap Optimize Single Day Route (2-Opt Shortest Smooth Path + MKDirections + Stay Durations)
    func smartOptimizeDayRoute(in tripID: UUID, day: Int) {
        Task {
            await optimizeDayRouteAsync(in: tripID, day: day)
        }
    }

    func optimizeDayRouteAsync(in tripID: UUID, day: Int) async {
        guard let tIdx = trips.firstIndex(where: { $0.id == tripID }) else { return }
        let trip = trips[tIdx]
        let dayStops = trip.stops.filter { $0.dayNumber == day }
        guard !dayStops.isEmpty else { return }

        isOptimizingRoute = true
        defer { isOptimizingRoute = false }

        let startMin = RouteOptimizerService.shared.dayStartMinutes(
            day: day,
            totalDays: trip.totalDays,
            flight: trip.flightSchedule
        )
        let outcome = await RouteOptimizerService.shared.optimizeSingleDay(
            stops: dayStops,
            dayNumber: day,
            dayStartMinutes: startMin
        )

        guard let latestIdx = trips.firstIndex(where: { $0.id == tripID }) else { return }
        let otherStops = trips[latestIdx].stops.filter { $0.dayNumber != day }
        trips[latestIdx].stops = otherStops + outcome.optimizedStops
        saveTrips()

        if outcome.distanceSavedKm >= 0.4 {
            showToast(String(format: "✨ Day %d optimized! Saved %.1f km detour", day, outcome.distanceSavedKm))
        } else {
            showToast("✨ Day \(day) route & stay times optimized!")
        }
    }

    /// 1-Tap Multi-Day Spatial Clustering + Route & Stay-Time Optimization across the ENTIRE trip!
    func optimizeWholeTripAsync(in tripID: UUID) async {
        guard let tIdx = trips.firstIndex(where: { $0.id == tripID }) else { return }
        let trip = trips[tIdx]
        guard !trip.stops.isEmpty else { return }

        isOptimizingRoute = true
        defer { isOptimizingRoute = false }

        let result = await RouteOptimizerService.shared.clusterAndOptimizeWholeTrip(
            allStops: trip.stops,
            destination: trip.destinationCity,
            totalDays: trip.totalDays,
            flightSchedule: trip.flightSchedule
        )

        guard let latestIdx = trips.firstIndex(where: { $0.id == tripID }) else { return }
        trips[latestIdx].stops = result.stops
        saveTrips()

        if result.savedKm >= 0.5 {
            showToast(String(format: "✨ Whole trip optimized! Saved %.1f km", result.savedKm))
        } else {
            showToast("✨ All \(trip.totalDays) days clustered & route-optimized!")
        }
    }

    /// Dump All Places -> Create & Auto-Optimize Multi-Day Trip in One Shot!
    func createAndOptimizeDumpedPlacesTrip(
        destination: String,
        days: Int,
        flightSchedule: FlightScheduleInput,
        places: [RecommendedPlace]
    ) async -> Trip {
        isOptimizingRoute = true
        defer { isOptimizingRoute = false }

        for place in places where place.source != .flight {
            if !curatedAndDiscoveredPlaces.contains(where: {
                $0.name.caseInsensitiveCompare(place.name) == .orderedSame &&
                $0.city.caseInsensitiveCompare(place.city) == .orderedSame
            }) {
                curatedAndDiscoveredPlaces.insert(place, at: 0)
            }
        }
        savePlaces()

        let rawStops: [ItineraryStop] = places.map { place in
            ItineraryStop(
                place: place,
                dayNumber: 1,
                startTime: "09:00 AM",
                stayDurationMinutes: place.suggestedDurationMinutes,
                customNotes: place.insiderTip,
                estimatedCost: estimatedCost(for: place.priceLevel),
                isMustVisit: true
            )
        }

        let optimized = await RouteOptimizerService.shared.clusterAndOptimizeWholeTrip(
            allStops: rawStops,
            destination: destination,
            totalDays: max(1, days),
            flightSchedule: flightSchedule.includeFlights ? flightSchedule : nil
        )

        let newTrip = Trip(
            title: "\(destination) \(days)-Day Optimized Route",
            destinationCity: destination,
            startDate: Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date(),
            totalDays: max(1, days),
            coverSymbol: "point.topleft.down.to.point.bottomright.curvepath.fill",
            coverThemeHex: "obsidian",
            notes: "Auto-clustered & route-optimized across \(places.count) handpicked spots.",
            flightSchedule: flightSchedule.includeFlights ? flightSchedule : nil,
            stops: optimized.stops
        )
        trips.insert(newTrip, at: 0)
        saveTrips()
        showToast("✨ Organized \(places.count) places into smoothest \(days)-day route!")
        return newTrip
    }

    // MARK: - Signature Feature: Destination + Days -> Live AI Web Research

    func runAITripResearch(
        destination: String,
        days: Int,
        flightSchedule: FlightScheduleInput,
        selectedVibes: [String],
        extraPrompt: String
    ) async throws {
        isGeneratingAI = true
        researchStageMessage = "Researching \(destination) eats & activities online..."
        defer { isGeneratingAI = false }

        let result = try await AITravelService.shared.researchTripOnline(
            destination: destination,
            days: days,
            flightSchedule: flightSchedule,
            selectedVibes: selectedVibes,
            extraPrompt: extraPrompt,
            preferences: preferences,
            apiKey: apiKey,
            curatedPool: curatedAndDiscoveredPlaces,
            onStageUpdate: { [weak self] msg in
                self?.researchStageMessage = msg
            }
        )

        // Cache newly discovered spots locally (skip flight milestone cards)
        for stop in result.stops where stop.place.source != .flight {
            if !curatedAndDiscoveredPlaces.contains(where: {
                $0.name.caseInsensitiveCompare(stop.place.name) == .orderedSame &&
                $0.city.caseInsensitiveCompare(stop.place.city) == .orderedSame
            }) {
                curatedAndDiscoveredPlaces.insert(stop.place, at: 0)
            }
        }
        savePlaces()
        activeResearchResult = result
        let placeCount = result.stops.filter { $0.place.source != .flight }.count
        showToast("Planned \(placeCount) local spots in \(destination)!")
    }

    func swapStopInResearchResult(stopID: UUID) {
        guard var current = activeResearchResult,
              let sIdx = current.stops.firstIndex(where: { $0.id == stopID }),
              !current.backupSuggestions.isEmpty else {
            showToast("No extra backup spots left to swap")
            return
        }

        let oldPlace = current.stops[sIdx].place
        let replacement = current.backupSuggestions.removeFirst()
        current.backupSuggestions.append(oldPlace)

        current.stops[sIdx].place = replacement
        current.stops[sIdx].customNotes = replacement.insiderTip
        current.stops[sIdx].estimatedCost = estimatedCost(for: replacement.priceLevel)
        activeResearchResult = current
        showToast("Swapped in \(replacement.name)")
    }

    func removeStopInResearchResult(stopID: UUID) {
        guard var current = activeResearchResult else { return }
        current.stops.removeAll { $0.id == stopID }
        activeResearchResult = current
    }

    @discardableResult
    func saveResearchResultAsTrip(_ result: AIResearchPlanResult) -> Trip {
        let stopsWithStay = result.stops.map { s -> ItineraryStop in
            var copy = s
            if copy.stayDurationMinutes == nil {
                copy.stayDurationMinutes = copy.place.suggestedDurationMinutes
            }
            return copy
        }
        let newTrip = Trip(
            title: "\(result.destination) \(result.days)-Day Eat & Play",
            destinationCity: result.destination,
            startDate: Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date(),
            totalDays: result.days,
            coverSymbol: "sparkles",
            coverThemeHex: "obsidian",
            notes: result.researchTakeaway,
            flightSchedule: result.flightInfo,
            stops: stopsWithStay
        )
        trips.insert(newTrip, at: 0)
        saveTrips()
        showToast("Saved to My Trips!")
        Task {
            for d in 1...newTrip.totalDays {
                await refreshDayTimings(in: newTrip.id, day: d)
            }
        }
        return newTrip
    }

    // MARK: - Live Apple MapKit Search & AI Generation

    func performMapKitSearch(query: String, cityHint: String?) async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            liveMapResults = []
            return
        }
        isSearchingMap = true
        defer { isSearchingMap = false }
        do {
            liveMapResults = try await MapSearchService.shared.searchPlaces(query: trimmed, cityHint: cityHint)
        } catch {
            liveMapResults = []
        }
    }

    func generateAIPlaces(city: String, customFocus: String) async throws {
        isGeneratingAI = true
        defer { isGeneratingAI = false }
        let newPlaces = try await AITravelService.shared.generateRecommendations(
            city: city,
            customFocus: customFocus,
            preferences: preferences,
            apiKey: apiKey
        )
        for place in newPlaces.reversed() {
            if !curatedAndDiscoveredPlaces.contains(where: {
                $0.name.caseInsensitiveCompare(place.name) == .orderedSame &&
                $0.city.caseInsensitiveCompare(place.city) == .orderedSame
            }) {
                curatedAndDiscoveredPlaces.insert(place, at: 0)
            }
        }
        savePlaces()
        showToast("Generated \(newPlaces.count) AI picks for \(city == "All Cities" ? "Tokyo" : city)")
    }

    func generateAIItinerary(for tripID: UUID, vibeNotes: String, replaceExisting: Bool) async throws {
        guard let idx = trips.firstIndex(where: { $0.id == tripID }) else { return }
        isGeneratingAI = true
        defer { isGeneratingAI = false }

        let trip = trips[idx]
        let generatedStops = try await AITravelService.shared.generateCustomItinerary(
            destination: trip.destinationCity,
            days: trip.totalDays,
            vibeNotes: vibeNotes,
            preferences: preferences,
            apiKey: apiKey
        )

        if replaceExisting {
            trips[idx].stops = generatedStops
        } else {
            trips[idx].stops.append(contentsOf: generatedStops)
        }

        for stop in generatedStops {
            if !curatedAndDiscoveredPlaces.contains(where: { $0.name == stop.place.name }) {
                curatedAndDiscoveredPlaces.insert(stop.place, at: 0)
            }
        }
        savePlaces()
        saveTrips()
        showToast("AI customized \(trip.title)!")
    }

    func estimatedCost(for level: BudgetLevel) -> Double {
        switch level {
        case .budget: return 12
        case .moderate: return 28
        case .upscale: return 65
        case .luxury: return 140
        }
    }

    // MARK: - Persistence & Toast

    func savePreferencesAndKey() {
        if let data = try? JSONEncoder().encode(preferences) {
            UserDefaults.standard.set(data, forKey: prefsKey)
        }
        UserDefaults.standard.set(apiKey, forKey: apiKeyStorageKey)
        UserDefaults.standard.set(flightAPIKey, forKey: flightAPIKeyStorageKey)
        UserDefaults.standard.set(googleClientID, forKey: googleClientIDStorageKey)
    }

    private func saveGoogleUser() {
        if let currentUser, let data = try? JSONEncoder().encode(currentUser) {
            UserDefaults.standard.set(data, forKey: googleUserStorageKey)
        } else {
            UserDefaults.standard.removeObject(forKey: googleUserStorageKey)
        }
    }

    func showToast(_ message: String) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
            activeToast = message
        }
        Task {
            try? await Task.sleep(for: .seconds(2.4))
            if activeToast == message {
                withAnimation(.easeOut(duration: 0.25)) {
                    activeToast = nil
                }
            }
        }
    }

    private func loadAll() {
        if let userData = UserDefaults.standard.data(forKey: googleUserStorageKey),
           let decodedUser = try? JSONDecoder().decode(GoogleUserProfile.self, from: userData) {
            self.currentUser = decodedUser
        }
        self.googleClientID = UserDefaults.standard.string(forKey: googleClientIDStorageKey) ?? ""

        if let data = try? Data(contentsOf: placesFileURL),
           let decoded = try? JSONDecoder().decode([RecommendedPlace].self, from: data),
           !decoded.isEmpty {
            self.curatedAndDiscoveredPlaces = decoded
        } else {
            self.curatedAndDiscoveredPlaces = CuratedPlacesData.places
            savePlaces()
        }

        if let data = try? Data(contentsOf: activeTripsFileURL),
           let decoded = try? JSONDecoder().decode([Trip].self, from: data) {
            self.trips = decoded
        } else if let guestData = try? Data(contentsOf: tripsFileURL),
                  let guestDecoded = try? JSONDecoder().decode([Trip].self, from: guestData) {
            self.trips = guestDecoded
            saveTrips()
        } else {
            self.trips = CuratedPlacesData.starterTrips()
            saveTrips()
        }

        if let savedStrings = UserDefaults.standard.stringArray(forKey: activeSavedIDsKey) {
            self.savedPlaceIDs = Set(savedStrings.compactMap(UUID.init(uuidString:)))
        } else if let guestStrings = UserDefaults.standard.stringArray(forKey: savedIDsKey) {
            self.savedPlaceIDs = Set(guestStrings.compactMap(UUID.init(uuidString:)))
        }

        if let prefData = UserDefaults.standard.data(forKey: prefsKey),
           let decodedPref = try? JSONDecoder().decode(UserPreferences.self, from: prefData) {
            self.preferences = decodedPref
        }

        self.apiKey = UserDefaults.standard.string(forKey: apiKeyStorageKey) ?? ""
        self.flightAPIKey = UserDefaults.standard.string(forKey: flightAPIKeyStorageKey) ?? ""

        // Auto-migrate retired gemini-2.5-flash model name & activate Apple Intelligence when no Cloud key is saved
        if self.preferences.aiModelName == "gemini-2.5-flash" {
            self.preferences.aiModelName = self.apiKey.isEmpty ? "apple-foundation-on-device" : "gemini-3.5-flash-lite"
        }
        if self.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && self.preferences.aiProvider == .gemini {
            self.preferences.aiProvider = .appleIntelligence
            self.preferences.aiModelName = "apple-foundation-on-device"
        }
        if let pinnedStr = UserDefaults.standard.string(forKey: pinnedWidgetTripKey),
           let pinnedUUID = UUID(uuidString: pinnedStr) {
            self.pinnedWidgetTripID = pinnedUUID
        }
        refreshWidgetSnapshot()

        // Automatically sync any cloud-shared trips on launch so pre-existing codes (e.g. WC-NGAVBS) publish to live cloud
        let sharedIDs = self.trips.filter(\.isCloudShared).map(\.id)
        if !sharedIDs.isEmpty {
            Task {
                for tid in sharedIDs {
                    await self.syncSharedTripNow(tid, silent: true)
                }
            }
        }
    }

    private func savePlaces() {
        if let data = try? JSONEncoder().encode(curatedAndDiscoveredPlaces) {
            try? data.write(to: placesFileURL, options: .atomic)
        }
    }

    private func saveTrips(changedTripID: UUID? = nil) {
        if let changedTripID,
           let idx = trips.firstIndex(where: { $0.id == changedTripID }),
           trips[idx].isCloudShared {
            trips[idx].syncRevision += 1
            trips[idx].lastUpdatedBy = activeActorDisplayName
            let snapshot = trips[idx]
            let actor = activeActorDisplayName
            Task {
                let ok = await TripCloudSyncService.shared.pushSharedTrip(snapshot, updatedBy: actor)
                if ok, let latestIdx = self.trips.firstIndex(where: { $0.id == changedTripID }) {
                    self.trips[latestIdx].lastSyncedAt = Date()
                    self.saveTripsLocallyOnly()
                }
            }
        } else {
            // Also push any cloud-shared trips whose stops were modified via general saveTrips()
            for idx in trips.indices where trips[idx].isCloudShared {
                trips[idx].syncRevision += 1
                trips[idx].lastUpdatedBy = activeActorDisplayName
                let snapshot = trips[idx]
                let tid = snapshot.id
                let actor = activeActorDisplayName
                Task {
                    let ok = await TripCloudSyncService.shared.pushSharedTrip(snapshot, updatedBy: actor)
                    if ok, let latestIdx = self.trips.firstIndex(where: { $0.id == tid }) {
                        self.trips[latestIdx].lastSyncedAt = Date()
                        self.saveTripsLocallyOnly()
                    }
                }
            }
        }
        saveTripsLocallyOnly()
    }

    private func saveTripsLocallyOnly() {
        if let data = try? JSONEncoder().encode(trips) {
            try? data.write(to: activeTripsFileURL, options: .atomic)
        }
        refreshWidgetSnapshot()
    }

    private func saveSavedIDs() {
        let strings = savedPlaceIDs.map(\.uuidString)
        UserDefaults.standard.set(strings, forKey: activeSavedIDsKey)
    }
}
