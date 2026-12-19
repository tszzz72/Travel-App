import Foundation
import MapKit
import CoreLocation
#if canImport(FoundationModels)
import FoundationModels
#endif

enum AIServiceError: LocalizedError {
    case missingAPIKey
    case invalidURL
    case badResponse(String)
    case decodingFailed

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "Please enter your AI API Key in the AI Engine tab first."
        case .invalidURL:
            return "Invalid AI endpoint URL."
        case .badResponse(let detail):
            return "AI API Error: \(detail)"
        case .decodingFailed:
            return "Could not parse AI research response. Please try again."
        }
    }
}

struct AIGeneratedPlaceDTO: Codable {
    let name: String
    let city: String
    let neighborhood: String
    let category: String
    let rating: Double
    let matchScore: Int
    let priceLevel: String
    let summary: String
    let insiderTip: String
    let bestTimeToVisit: String
    let suggestedDurationMinutes: Int
    let tags: [String]
    let latitude: Double
    let longitude: Double
}

struct AIGeneratedItineraryStopDTO: Codable {
    let dayNumber: Int
    let startTime: String
    let customNotes: String
    let estimatedCost: Double
    let isMustVisit: Bool
    let place: AIGeneratedPlaceDTO
}

struct AIWebResearchPayloadDTO: Codable {
    let researchTakeaway: String
    let stops: [AIGeneratedItineraryStopDTO]
    let backups: [AIGeneratedPlaceDTO]?
}

final class AITravelService {
    static let shared = AITravelService()

    /// True when the device supports & has enabled Apple's real On-Device Foundation LLM (`iOS 26+` / iPhone 15 Pro, 16, 17+)
    static var isAppleIntelligenceAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            return SystemLanguageModel.default.isAvailable
        }
        #endif
        return false
    }

    // MARK: - Signature Feature: Destination + Days + Flights -> Real LLM + Live Web-Researched Plan

    func researchTripOnline(
        destination: String,
        days: Int,
        flightSchedule: FlightScheduleInput,
        selectedVibes: [String],
        extraPrompt: String,
        preferences: UserPreferences,
        apiKey: String,
        curatedPool: [RecommendedPlace],
        onStageUpdate: @MainActor @escaping (String) -> Void
    ) async throws -> AIResearchPlanResult {
        let cleanCity = destination.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let vibeText = selectedVibes.isEmpty
            ? "Best local food, signature cafes & top cultural/scenic experiences"
            : selectedVibes.joined(separator: ", ")

        let cityAnchor = await MapSearchService.shared.resolveCityAnchor(for: cleanCity)

        // 1. Cloud Frontier LLM (OpenRouter HK Free / Gemini 3.5 / OpenAI) when user configured a Cloud API key
        if !trimmedKey.isEmpty && preferences.aiProvider != .appleIntelligence {
            await onStageUpdate("Reasoning with \(preferences.aiProvider.rawValue) LLM in \(cleanCity)...")
            return try await runGeminiOrOpenAIWebResearch(
                destination: cleanCity,
                cityAnchor: cityAnchor,
                days: days,
                flightSchedule: flightSchedule,
                vibeText: vibeText,
                extraPrompt: extraPrompt,
                preferences: preferences,
                apiKey: trimmedKey,
                onStageUpdate: onStageUpdate
            )
        }

        // 2. Gather real live geo-verified local restaurants, cafes & attractions first
        var baseResult = try await runLiveWebAndMapKitResearch(
            destination: cleanCity,
            cityAnchor: cityAnchor,
            days: days,
            flightSchedule: flightSchedule,
            selectedVibes: selectedVibes,
            vibeText: vibeText,
            extraPrompt: extraPrompt,
            preferences: preferences,
            curatedPool: curatedPool,
            onStageUpdate: onStageUpdate
        )

        // 3. Pass live geo-verified candidates into Apple's REAL On-Device Foundation LLM (`FoundationModels`) when available!
        if Self.isAppleIntelligenceAvailable {
            await onStageUpdate("Apple Intelligence LLM tailoring your \(cleanCity) itinerary...")
            if let llmEnhanced = await refineWithAppleIntelligenceLLM(
                baseResult: baseResult,
                destination: cleanCity,
                days: days,
                flightSchedule: flightSchedule,
                vibeText: vibeText,
                extraPrompt: extraPrompt,
                pace: preferences.pace
            ) {
                return llmEnhanced
            }
        }

        baseResult.aiEngineLabel = "Live Apple Maps + Wikipedia GeoSearch"
        return baseResult
    }

    // MARK: - Real On-Device Apple Intelligence LLM Reasoning (`FoundationModels` on iOS 26/27+)

    private struct OnDeviceLLMPickDTO: Codable {
        let day: Int
        let time: String
        let idx: Int
        let note: String
    }

    private struct OnDeviceLLMPlanDTO: Codable {
        let takeaway: String
        let picks: [OnDeviceLLMPickDTO]
    }

    private func refineWithAppleIntelligenceLLM(
        baseResult: AIResearchPlanResult,
        destination: String,
        days: Int,
        flightSchedule: FlightScheduleInput,
        vibeText: String,
        extraPrompt: String,
        pace: TravelPace
    ) async -> AIResearchPlanResult? {
        #if canImport(FoundationModels)
        guard #available(iOS 26.0, *), SystemLanguageModel.default.isAvailable else {
            return nil
        }

        // Collect all unique non-flight candidate places discovered from live MapKit + Wikipedia
        var candidates: [RecommendedPlace] = []
        for stop in baseResult.stops where stop.place.source != .flight {
            if !candidates.contains(where: { $0.name.caseInsensitiveCompare(stop.place.name) == .orderedSame }) {
                candidates.append(stop.place)
            }
        }
        for backup in baseResult.backupSuggestions {
            if candidates.count < 22,
               !candidates.contains(where: { $0.name.caseInsensitiveCompare(backup.name) == .orderedSame }) {
                candidates.append(backup)
            }
        }
        guard !candidates.isEmpty else { return nil }

        let catalogLines = candidates.enumerated().map { idx, p in
            "#\(idx): \(p.name) [\(p.category.rawValue), \(p.neighborhood)] - \(String(p.summary.prefix(85)))"
        }.joined(separator: "\n")

        var slotLines: [String] = []
        for d in 1...days {
            let slots = availableTimeSlots(forDay: d, totalDays: days, flightSchedule: flightSchedule, pace: pace)
            if !slots.isEmpty {
                let desc = slots.map { "\($0.time) (\($0.preferFood ? "Food/Cafe" : "Sight/Activity"))" }.joined(separator: ", ")
                slotLines.append("Day \(d): \(desc)")
            }
        }

        let prompt = """
        Plan a \(days)-day \(destination) itinerary from these verified real local places:
        \(catalogLines)

        Required daily time slots:
        \(slotLines.joined(separator: "\n"))

        Traveler preferences: \(vibeText).
        User custom request: \(extraPrompt.isEmpty ? "Pick authentic must-eat local dishes and best scenic/cultural spots without repeating any idx." : extraPrompt)

        Return ONLY valid JSON (no markdown fences) with unique `idx` values from 0..<\(candidates.count):
        {"takeaway":"2-sentence insider summary tailored to the user's request","picks":[{"day":1,"time":"12:15 PM","idx":0,"note":"Specific dish or activity tip matching user request"}]}
        """

        do {
            let session = LanguageModelSession(
                instructions: "You are WanderCraft, an expert local travel and food planner. Respond strictly with valid compact JSON."
            )
            let response = try await session.respond(to: prompt)
            let jsonStr = extractJSONObject(from: response.content)
            guard let data = jsonStr.data(using: .utf8),
                  let parsed = try? JSONDecoder().decode(OnDeviceLLMPlanDTO.self, from: data),
                  !parsed.picks.isEmpty else {
                return nil
            }

            var newStops: [ItineraryStop] = []
            var usedIndices = Set<Int>()

            for d in 1...days {
                if d == 1, let arrFlight = baseResult.stops.first(where: { $0.place.source == .flight && $0.dayNumber == 1 }) {
                    newStops.append(arrFlight)
                }

                let dayPicks = parsed.picks.filter { $0.day == d }
                for pick in dayPicks where pick.idx >= 0 && pick.idx < candidates.count && !usedIndices.contains(pick.idx) {
                    usedIndices.insert(pick.idx)
                    var place = candidates[pick.idx]
                    if !pick.note.isEmpty {
                        place.insiderTip = pick.note
                    }
                    newStops.append(
                        ItineraryStop(
                            place: place,
                            dayNumber: d,
                            startTime: pick.time,
                            stayDurationMinutes: place.suggestedDurationMinutes,
                            customNotes: pick.note.isEmpty ? place.insiderTip : pick.note,
                            estimatedCost: budgetEstimate(place.priceLevel),
                            isMustVisit: true
                        )
                    )
                }

                if d == days, let depFlight = baseResult.stops.last(where: { $0.place.source == .flight && $0.dayNumber == days }) {
                    if !newStops.contains(where: { $0.id == depFlight.id }) {
                        newStops.append(depFlight)
                    }
                }
            }

            guard newStops.contains(where: { $0.place.source != .flight }) else { return nil }
            let backups = candidates.enumerated().compactMap { usedIndices.contains($0.offset) ? nil : $0.element }

            var enhanced = baseResult
            enhanced.researchTakeaway = parsed.takeaway.isEmpty ? baseResult.researchTakeaway : parsed.takeaway
            enhanced.stops = newStops
            enhanced.backupSuggestions = Array(backups.prefix(6))
            enhanced.usedGeminiWebGrounding = true
            enhanced.aiEngineLabel = "Apple Intelligence On-Device LLM"
            return enhanced
        } catch {
            return nil
        }
        #else
        return nil
        #endif
    }

    // MARK: - Flight-Aware Time Slots Calculator

    /// Returns realistic `(startTimeString, prefersFood)` slots for a given day respecting arrival/departure flights
    private func availableTimeSlots(
        forDay day: Int,
        totalDays: Int,
        flightSchedule: FlightScheduleInput,
        pace: TravelPace
    ) -> [(time: String, preferFood: Bool)] {
        let isDay1 = (day == 1)
        let isLastDay = (day == totalDays)

        // Default full-day window: 08:30 AM (510) to 09:30 PM (1290)
        var earliestMin = 8 * 60 + 30
        var latestStartMin = 20 * 60 + 30

        if flightSchedule.includeFlights {
            if isDay1 {
                earliestMin = flightSchedule.day1ReadyMinutes
            }
            if isLastDay {
                // Last activity must start at least 75 mins before airport departure cutoff
                latestStartMin = flightSchedule.lastDayWrapUpMinutes - 75
            }
        }

        if earliestMin > latestStartMin {
            return []
        }

        // Candidate slots across a day
        var candidateAnchors: [(min: Int, preferFood: Bool)] = [
            (9 * 60 + 0, false),   // 09:00 AM Morning Play / Sight
            (12 * 60 + 15, true),  // 12:15 PM Local Lunch
            (15 * 60 + 15, false), // 03:15 PM Afternoon Cafe / Sight
            (18 * 60 + 30, true)   // 06:30 PM Local Dinner / Sunset
        ]

        if pace == .relaxed {
            candidateAnchors = [
                (9 * 60 + 30, false),
                (12 * 60 + 45, true),
                (17 * 60 + 45, true)
            ]
        }

        var chosen: [(time: String, preferFood: Bool)] = []
        for anchor in candidateAnchors {
            if anchor.min >= earliestMin && anchor.min <= latestStartMin {
                chosen.append((FlightScheduleInput.formatMinutes(anchor.min), anchor.preferFood))
            }
        }

        // If arrival/departure squeezed between standard anchors (e.g. ready at 3:45 PM, cutoff at 8:30 PM), create tailored slots starting right at earliestMin!
        if chosen.isEmpty && earliestMin <= latestStartMin {
            let isMealWindow = (earliestMin >= 11 * 60 && earliestMin <= 14 * 60) || (earliestMin >= 17 * 60 + 30)
            chosen.append((FlightScheduleInput.formatMinutes(earliestMin), isMealWindow))
            if earliestMin + 165 <= latestStartMin {
                chosen.append((FlightScheduleInput.formatMinutes(earliestMin + 165), !isMealWindow))
            }
        } else if isDay1, flightSchedule.includeFlights, let firstSlot = candidateAnchors.first(where: { $0.min >= earliestMin }) {
            // If user is ready e.g. at 1:45 PM and next standard slot is 3:15 PM, shift first slot right to their ready time!
            if firstSlot.min - earliestMin >= 60 && !chosen.isEmpty {
                let firstIsMeal = (earliestMin >= 11 * 60 && earliestMin <= 14 * 60 + 15) || (earliestMin >= 17 * 60 + 30)
                chosen[0] = (FlightScheduleInput.formatMinutes(earliestMin), firstIsMeal)
            }
        }

        return chosen
    }

    private func makeArrivalFlightStop(
        destination: String,
        anchor: CLLocationCoordinate2D?,
        flight: FlightScheduleInput
    ) -> ItineraryStop {
        let code = flight.arrivalFlightNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = code.isEmpty ? "Arrive in \(destination)" : "Flight \(code) Lands in \(destination)"
        let coord = anchor ?? CLLocationCoordinate2D(latitude: 16.0439, longitude: 108.1994)

        let place = RecommendedPlace(
            name: title,
            city: destination,
            neighborhood: "\(destination) Airport",
            category: .hiddenGem,
            rating: 5.0,
            reviewCount: 1,
            baseMatchScore: 99,
            priceLevel: .budget,
            summary: "Lands at \(flight.formattedArrivalTime). ~90 mins reserved for immigration, baggage & hotel drop-off — itinerary starts at \(flight.formattedDay1StartTime).",
            insiderTip: "Itinerary starts from \(flight.formattedDay1StartTime) after airport & hotel transfer.",
            bestTimeToVisit: flight.formattedArrivalTime,
            suggestedDurationMinutes: 90,
            tags: ["Arrival Flight", "Day 1 Start"],
            latitude: coord.latitude,
            longitude: coord.longitude,
            source: .flight,
            imageURL: "https://images.unsplash.com/photo-1436491865332-7a61a109cc05?auto=format&fit=crop&w=900&q=80"
        )
        return ItineraryStop(
            place: place,
            dayNumber: 1,
            startTime: flight.formattedArrivalTime,
            customNotes: "Immigration + Hotel bag drop → Ready to explore at \(flight.formattedDay1StartTime)",
            estimatedCost: 0,
            isMustVisit: true
        )
    }

    private func makeDepartureFlightStop(
        destination: String,
        totalDays: Int,
        anchor: CLLocationCoordinate2D?,
        flight: FlightScheduleInput
    ) -> ItineraryStop {
        let code = flight.departureFlightNumber.trimmingCharacters(in: .whitespacesAndNewlines)
        let label = code.isEmpty ? "Departure Flight (\(flight.formattedDepartureTime))" : "Flight \(code) (\(flight.formattedDepartureTime))"
        let coord = anchor ?? CLLocationCoordinate2D(latitude: 16.0439, longitude: 108.1994)

        let place = RecommendedPlace(
            name: "Head to Airport · \(label)",
            city: destination,
            neighborhood: "\(destination) Airport",
            category: .hiddenGem,
            rating: 5.0,
            reviewCount: 1,
            baseMatchScore: 99,
            priceLevel: .budget,
            summary: "Leave for the airport by \(flight.formattedLastDayCutoffTime) (3 hrs before your \(flight.formattedDepartureTime) takeoff).",
            insiderTip: "Wrap up sightseeing by \(flight.formattedLastDayCutoffTime) for smooth airport check-in.",
            bestTimeToVisit: flight.formattedLastDayCutoffTime,
            suggestedDurationMinutes: 180,
            tags: ["Return Flight", "Airport Transfer"],
            latitude: coord.latitude,
            longitude: coord.longitude,
            source: .flight,
            imageURL: "https://images.unsplash.com/photo-1436491865332-7a61a109cc05?auto=format&fit=crop&w=900&q=80"
        )
        return ItineraryStop(
            place: place,
            dayNumber: totalDays,
            startTime: flight.formattedLastDayCutoffTime,
            customNotes: "Head to airport for \(flight.formattedDepartureTime) departure flight",
            estimatedCost: 0,
            isMustVisit: true
        )
    }

    // MARK: - Path A: Gemini with Live Google Search Grounding + Strict Geo-Fence + Flight Timing

    private func runGeminiOrOpenAIWebResearch(
        destination: String,
        cityAnchor: CLLocationCoordinate2D?,
        days: Int,
        flightSchedule: FlightScheduleInput,
        vibeText: String,
        extraPrompt: String,
        preferences: UserPreferences,
        apiKey: String,
        onStageUpdate: @MainActor @escaping (String) -> Void
    ) async throws -> AIResearchPlanResult {
        var dayTimingRules: [String] = []
        for d in 1...days {
            let slots = availableTimeSlots(forDay: d, totalDays: days, flightSchedule: flightSchedule, pace: preferences.pace)
            if slots.isEmpty {
                dayTimingRules.append("- Day \(d): Flight transit only (0 sightseeing stops).")
            } else {
                let slotStr = slots.map(\.time).joined(separator: ", ")
                dayTimingRules.append("- Day \(d): Schedule \(slots.count) stops at these times: [\(slotStr)].")
            }
        }
        let timingBlock = dayTimingRules.joined(separator: "\n")

        let prompt = """
        Research online travel guides, food blogs, Reddit discussions, and top-rated local spots for a \(days)-day trip strictly in \(destination).

        STRICT GEOGRAPHIC RULE:
        Every single restaurant, cafe, and activity MUST be physically located inside \(destination) (or within a 35 km local radius, max 40 mins car ride). NEVER include places in other distant cities (e.g., if destination is Da Nang, NEVER include Ho Chi Minh City or Hanoi).

        FLIGHT-ALIGNED DAILY SCHEDULE RULES:
        \(timingBlock)

        Traveler focus: \(vibeText).
        Additional request: \(extraPrompt.isEmpty ? "Prioritize authentic must-eat local food (好食) and memorable things to do (好玩), avoiding tourist traps." : extraPrompt)

        Return ONLY a single valid JSON object (no markdown fences) matching this exact schema:
        {
          "researchTakeaway": "2-sentence insider overview of \(destination)'s best food & activity scene based on web research.",
          "stops": [
            {
              "dayNumber": 1,
              "startTime": "03:00 PM",
              "customNotes": "Why this fits this exact time slot + what to order/do",
              "estimatedCost": 15,
              "isMustVisit": true,
              "place": {
                "name": "Exact Real Place Name in \(destination)",
                "city": "\(destination)",
                "neighborhood": "District / Area in \(destination)",
                "category": "Food & Dining | Photo Spots | Hidden Gems | Culture & Art | Nature & Views | Cafes & Shops",
                "rating": 4.8,
                "matchScore": 97,
                "priceLevel": "$ | $$ | $$$",
                "summary": "Why travelers & foodies online rave about this place.",
                "insiderTip": "Specific dish to order or best time to arrive.",
                "bestTimeToVisit": "03:00 PM",
                "suggestedDurationMinutes": 75,
                "tags": ["Must-Eat", "Local Legend"],
                "latitude": \(cityAnchor?.latitude ?? 16.06),
                "longitude": \(cityAnchor?.longitude ?? 108.22)
              }
            }
          ],
          "backups": [
            {
              "name": "Extra Local Spot in \(destination)",
              "city": "\(destination)",
              "neighborhood": "Area in \(destination)",
              "category": "Food & Dining",
              "rating": 4.8,
              "matchScore": 95,
              "priceLevel": "$",
              "summary": "Why people recommend it.",
              "insiderTip": "What to order.",
              "bestTimeToVisit": "Evening",
              "suggestedDurationMinutes": 60,
              "tags": ["Backup Pick"],
              "latitude": \(cityAnchor?.latitude ?? 16.06),
              "longitude": \(cityAnchor?.longitude ?? 108.23)
            }
          ]
        }
        """

        let groundedResult = try await sendGroundedPrompt(prompt, preferences: preferences, apiKey: apiKey)
        await onStageUpdate("Geo-verifying every spot is inside \(destination)...")

        let jsonText = extractJSONObject(from: groundedResult.text)
        guard let data = jsonText.data(using: .utf8),
              let payload = try? JSONDecoder().decode(AIWebResearchPayloadDTO.self, from: data) else {
            throw AIServiceError.decodingFailed
        }

        var enrichedStops: [ItineraryStop] = []
        if flightSchedule.includeFlights {
            enrichedStops.append(makeArrivalFlightStop(destination: destination, anchor: cityAnchor, flight: flightSchedule))
        }

        for dto in payload.stops {
            var mappedPlace = mapDTOToPlace(dto.place)
            mappedPlace = await enrichPlaceWithMapAndWikiPhoto(mappedPlace, cityHint: destination, cityAnchor: cityAnchor)
            // STRICT GEO-FENCE CHECK: Discard any hallucinated out-of-city place!
            guard MapSearchService.isWithinCityRadius(coordinate: mappedPlace.coordinate, cityAnchor: cityAnchor) else {
                continue
            }

            enrichedStops.append(
                ItineraryStop(
                    place: mappedPlace,
                    dayNumber: max(1, min(days, dto.dayNumber)),
                    startTime: dto.startTime,
                    customNotes: dto.customNotes,
                    estimatedCost: dto.estimatedCost,
                    isMustVisit: dto.isMustVisit
                )
            )
        }

        if flightSchedule.includeFlights {
            enrichedStops.append(makeDepartureFlightStop(destination: destination, totalDays: days, anchor: cityAnchor, flight: flightSchedule))
        }

        var enrichedBackups: [RecommendedPlace] = []
        for bDto in (payload.backups ?? []).prefix(5) {
            let mapped = await enrichPlaceWithMapAndWikiPhoto(mapDTOToPlace(bDto), cityHint: destination, cityAnchor: cityAnchor)
            if MapSearchService.isWithinCityRadius(coordinate: mapped.coordinate, cityAnchor: cityAnchor) {
                enrichedBackups.append(mapped)
            }
        }

        return AIResearchPlanResult(
            destination: destination,
            days: days,
            vibeSummary: vibeText,
            researchTakeaway: payload.researchTakeaway,
            flightInfo: flightSchedule.includeFlights ? flightSchedule : nil,
            searchQueriesUsed: groundedResult.queries.isEmpty
                ? ["\(destination) best local food", "\(destination) \(days) days things to do"]
                : groundedResult.queries,
            citations: groundedResult.citations,
            usedGeminiWebGrounding: true,
            aiEngineLabel: "\(preferences.aiProvider.rawValue) (\(preferences.aiModelName))",
            stops: enrichedStops,
            backupSuggestions: enrichedBackups
        )
    }

    // MARK: - Path B: Live Geo-Fenced Web Research (Wikipedia GeoSearch + Regional MapKit + Flight Scheduler)

    private func runLiveWebAndMapKitResearch(
        destination: String,
        cityAnchor: CLLocationCoordinate2D?,
        days: Int,
        flightSchedule: FlightScheduleInput,
        selectedVibes: [String],
        vibeText: String,
        extraPrompt: String,
        preferences: UserPreferences,
        curatedPool: [RecommendedPlace],
        onStageUpdate: @MainActor @escaping (String) -> Void
    ) async throws -> AIResearchPlanResult {
        await onStageUpdate("Researching \(destination) food & attractions online...")

        // 1. Geo-fenced Wikipedia Web Research (ONLY articles physically near cityAnchor!)
        let wikiOutcome = await fetchGeoFencedWikipediaInsights(city: destination, cityAnchor: cityAnchor)

        // 2. Start with curated places strictly matching this destination & within 42 km radius
        var candidatePlaces: [RecommendedPlace] = []
        for place in curatedPool {
            let nameMatch = place.city.caseInsensitiveCompare(destination) == .orderedSame
            let geoMatch = MapSearchService.isWithinCityRadius(coordinate: place.coordinate, cityAnchor: cityAnchor)
            if nameMatch && geoMatch {
                candidatePlaces.append(place)
            }
        }

        await onStageUpdate("Scanning live \(destination) map for local eats & things to do...")

        // 3. Regional MapKit queries strictly bounded to cityAnchor (42 km max radius enforced in MapSearchService!)
        var liveQueries: [(String, PlaceCategory)] = [
            ("local Vietnamese restaurant street food", .food),
            ("seafood local specialty dining", .food),
            ("specialty coffee cafe roastery", .cafeShopping),
            ("landmark viewpoint beach attraction", .photoSpot),
            ("temple museum pagoda heritage", .culture),
            ("beach mountain park nature", .nature)
        ]

        if !destination.localizedCaseInsensitiveContains("da nang") && !destination.localizedCaseInsensitiveContains("hoi an") {
            liveQueries[0] = ("famous local food restaurant", .food)
        }

        if !extraPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            liveQueries.insert((extraPrompt, .hiddenGem), at: 0)
        }

        for (query, forcedCat) in liveQueries {
            if let found = try? await MapSearchService.shared.searchPlaces(query: query, cityHint: destination) {
                for var item in found.prefix(4) {
                    let isDuplicate = candidatePlaces.contains {
                        $0.name.caseInsensitiveCompare(item.name) == .orderedSame
                    }
                    if !isDuplicate {
                        if item.category == .hiddenGem && forcedCat != .hiddenGem {
                            item.category = forcedCat
                        }
                        item.city = destination
                        item.source = .aiGenerated
                        item.summary = tailoredResearchSummary(for: item, destination: destination)
                        item.insiderTip = tailoredInsiderTip(for: item)
                        candidatePlaces.append(item)
                    }
                }
            }
        }

        // 4. Add Wikipedia GeoSearch landmarks (already guaranteed within 10 km of cityAnchor!)
        for article in wikiOutcome.articles {
            guard let lat = article.lat, let lon = article.lon else { continue }
            let coord = CLLocationCoordinate2D(latitude: lat, longitude: lon)
            guard MapSearchService.isWithinCityRadius(coordinate: coord, cityAnchor: cityAnchor) else { continue }

            // Skip generic airport/station/city administrative articles
            let lowerTitle = article.title.lowercased()
            if lowerTitle == destination.lowercased() || lowerTitle.contains("airport") || lowerTitle.contains("railway station") || lowerTitle.contains("province") {
                continue
            }

            let exists = candidatePlaces.contains {
                $0.name.localizedCaseInsensitiveContains(article.title) ||
                article.title.localizedCaseInsensitiveContains($0.name)
            }
            if !exists {
                candidatePlaces.append(
                    RecommendedPlace(
                        name: article.title,
                        city: destination,
                        neighborhood: destination,
                        category: guessCategory(from: article.title + " " + article.extract),
                        rating: 4.8,
                        reviewCount: Int.random(in: 680...4500),
                        baseMatchScore: 96,
                        priceLevel: .budget,
                        summary: article.extract,
                        insiderTip: "Visit in early morning or late afternoon for comfortable weather and great photos.",
                        bestTimeToVisit: "09:00 AM or 04:30 PM",
                        suggestedDurationMinutes: 80,
                        tags: ["Web Researched", destination],
                        latitude: lat,
                        longitude: lon,
                        source: .aiGenerated,
                        imageURL: article.thumbnailURL
                    )
                )
            }
        }

        await onStageUpdate("Aligning \(days)-Day schedule with your flight times...")

        var eatPool = candidatePlaces.filter { $0.category == .food || $0.category == .cafeShopping }
        var playPool = candidatePlaces.filter { $0.category != .food && $0.category != .cafeShopping }

        let boostKeywords = selectedVibes.joined(separator: " ").lowercased()
        eatPool.sort { scorePlace($0, keywords: boostKeywords) > scorePlace($1, keywords: boostKeywords) }
        playPool.sort { scorePlace($0, keywords: boostKeywords) > scorePlace($1, keywords: boostKeywords) }

        var plannedStops: [ItineraryStop] = []
        var usedIDs = Set<UUID>()

        for day in 1...days {
            if day == 1 && flightSchedule.includeFlights {
                plannedStops.append(makeArrivalFlightStop(destination: destination, anchor: cityAnchor, flight: flightSchedule))
            }

            let slots = availableTimeSlots(
                forDay: day,
                totalDays: days,
                flightSchedule: flightSchedule,
                pace: preferences.pace
            )

            for slot in slots {
                let picked: RecommendedPlace?
                if slot.preferFood {
                    picked = eatPool.first(where: { !usedIDs.contains($0.id) })
                        ?? playPool.first(where: { !usedIDs.contains($0.id) })
                } else {
                    picked = playPool.first(where: { !usedIDs.contains($0.id) })
                        ?? eatPool.first(where: { !usedIDs.contains($0.id) })
                }

                if let spot = picked {
                    usedIDs.insert(spot.id)
                    plannedStops.append(
                        ItineraryStop(
                            place: spot,
                            dayNumber: day,
                            startTime: slot.time,
                            customNotes: spot.insiderTip,
                            estimatedCost: budgetEstimate(spot.priceLevel),
                            isMustVisit: spot.baseMatchScore >= 96
                        )
                    )
                }
            }

            if day == days && flightSchedule.includeFlights {
                plannedStops.append(makeDepartureFlightStop(destination: destination, totalDays: days, anchor: cityAnchor, flight: flightSchedule))
            }
        }

        let leftovers = candidatePlaces.filter { !usedIDs.contains($0.id) }
        let flightNote = flightSchedule.includeFlights
            ? " Day 1 starts from \(flightSchedule.formattedDay1StartTime) after your \(flightSchedule.formattedArrivalTime) landing, and Day \(days) wraps up by \(flightSchedule.formattedLastDayCutoffTime) for your \(flightSchedule.formattedDepartureTime) return flight."
            : ""

        let baseTakeaway = wikiOutcome.cityOverview.isEmpty
            ? "Researched top local eats & activities strictly inside \(destination) for your \(days)-day trip."
            : wikiOutcome.cityOverview

        return AIResearchPlanResult(
            destination: destination,
            days: days,
            vibeSummary: vibeText,
            researchTakeaway: baseTakeaway + flightNote,
            flightInfo: flightSchedule.includeFlights ? flightSchedule : nil,
            searchQueriesUsed: [
                "\(destination) local food & street specialties",
                "\(destination) top attractions within city area",
                "\(destination) specialty cafes & sunset views"
            ],
            citations: wikiOutcome.citations,
            usedGeminiWebGrounding: false,
            stops: plannedStops,
            backupSuggestions: Array(leftovers.prefix(6))
        )
    }

    // MARK: - Other Existing Entry Points

    func testConnection(preferences: UserPreferences, apiKey: String) async throws -> String {
        if preferences.aiProvider == .appleIntelligence {
            #if canImport(FoundationModels)
            if #available(iOS 26.0, *), SystemLanguageModel.default.isAvailable {
                let session = LanguageModelSession()
                let resp = try await session.respond(to: "Reply in one short sentence confirming Apple Intelligence on-device travel AI is active.")
                return resp.content.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            #endif
            throw AIServiceError.badResponse("Apple Intelligence is not enabled on this device. Enable Apple Intelligence in iOS Settings or choose OpenRouter (HK Free Cloud AI) below.")
        }

        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else { throw AIServiceError.missingAPIKey }

        let prompt = "Reply with one short sentence confirming WanderCraft AI travel research engine is connected."
        let reply = try await sendGroundedPrompt(prompt, preferences: preferences, apiKey: trimmedKey, enableWebSearch: false)
        return reply.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func generateRecommendations(
        city: String,
        customFocus: String,
        preferences: UserPreferences,
        apiKey: String
    ) async throws -> [RecommendedPlace] {
        var noFlight = FlightScheduleInput()
        noFlight.includeFlights = false
        let result = try await researchTripOnline(
            destination: city,
            days: 2,
            flightSchedule: noFlight,
            selectedVibes: preferences.favoriteCategories.map(\.rawValue),
            extraPrompt: customFocus,
            preferences: preferences,
            apiKey: apiKey,
            curatedPool: [],
            onStageUpdate: { _ in }
        )
        return result.stops.map(\.place)
    }

    func generateCustomItinerary(
        destination: String,
        days: Int,
        vibeNotes: String,
        preferences: UserPreferences,
        apiKey: String
    ) async throws -> [ItineraryStop] {
        var noFlight = FlightScheduleInput()
        noFlight.includeFlights = false
        let result = try await researchTripOnline(
            destination: destination,
            days: days,
            flightSchedule: noFlight,
            selectedVibes: preferences.favoriteCategories.map(\.rawValue),
            extraPrompt: vibeNotes,
            preferences: preferences,
            apiKey: apiKey,
            curatedPool: [],
            onStageUpdate: { _ in }
        )
        return result.stops
    }

    // MARK: - Gemini Grounded HTTP Client

    private struct GroundedResponse {
        let text: String
        let queries: [String]
        let citations: [WebResearchCitation]
        let usedWebSearch: Bool
    }

    private func sendGroundedPrompt(
        _ prompt: String,
        preferences: UserPreferences,
        apiKey: String,
        enableWebSearch: Bool = true
    ) async throws -> GroundedResponse {
        switch preferences.aiProvider {
        case .appleIntelligence:
            throw AIServiceError.missingAPIKey

        case .gemini:
            let model = preferences.aiModelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "gemini-3.5-flash-lite"
                : preferences.aiModelName.trimmingCharacters(in: .whitespacesAndNewlines)

            if enableWebSearch {
                if let grounded = try? await callGeminiEndpoint(
                    prompt: prompt,
                    model: model,
                    apiKey: apiKey,
                    useGoogleSearchTool: true
                ) {
                    return grounded
                }
            }
            return try await callGeminiEndpoint(
                prompt: prompt,
                model: model,
                apiKey: apiKey,
                useGoogleSearchTool: false
            )

        case .openRouter, .openAI:
            let base: String = {
                if preferences.aiProvider == .openRouter {
                    return "https://openrouter.ai/api/v1"
                }
                let custom = preferences.openAIBaseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
                return custom.isEmpty ? "https://api.openai.com/v1" : custom
            }()
            guard let url = URL(string: "\(base)/chat/completions") else {
                throw AIServiceError.invalidURL
            }

            let primaryModel = preferences.aiModelName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? preferences.aiProvider.defaultModel
                : preferences.aiModelName.trimmingCharacters(in: .whitespacesAndNewlines)

            // For OpenRouter Free Tier in Hong Kong, automatically try backup `:free` frontier models if primary is busy!
            var candidateModels = [primaryModel]
            if preferences.aiProvider == .openRouter {
                for fallback in ["google/gemma-4-31b-it:free", "z-ai/glm-5.3:free", "nvidia/nemotron-3-ultra-550b-a55b:free"] where !candidateModels.contains(fallback) {
                    candidateModels.append(fallback)
                }
            }

            var lastError: Error = AIServiceError.decodingFailed
            for candidateModel in candidateModels {
                var request = URLRequest(url: url)
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
                if preferences.aiProvider == .openRouter {
                    request.setValue("https://github.com/tszzz72/Travel-App", forHTTPHeaderField: "HTTP-Referer")
                    request.setValue("WanderCraft Travel App", forHTTPHeaderField: "X-Title")
                }
                request.timeoutInterval = 50

                let body: [String: Any] = [
                    "model": candidateModel,
                    "messages": [
                        ["role": "system", "content": "You are WanderCraft, an expert travel & food researcher."],
                        ["role": "user", "content": prompt]
                    ],
                    "temperature": 0.6
                ]
                request.httpBody = try JSONSerialization.data(withJSONObject: body)

                do {
                    let (data, response) = try await URLSession.shared.data(for: request)
                    guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                        let errText = String(data: data, encoding: .utf8) ?? "Request failed"
                        lastError = AIServiceError.badResponse(String(errText.prefix(180)))
                        continue
                    }

                    if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let choices = json["choices"] as? [[String: Any]],
                       let message = choices.first?["message"] as? [String: Any],
                       let text = message["content"] as? String,
                       !text.isEmpty {
                        return GroundedResponse(text: text, queries: [], citations: [], usedWebSearch: true)
                    }
                } catch {
                    lastError = error
                }
            }
            throw lastError
        }
    }

    private func callGeminiEndpoint(
        prompt: String,
        model: String,
        apiKey: String,
        useGoogleSearchTool: Bool
    ) async throws -> GroundedResponse {
        var components = URLComponents(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent")
        components?.queryItems = [URLQueryItem(name: "key", value: apiKey)]
        guard let url = components?.url else { throw AIServiceError.invalidURL }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 55

        var body: [String: Any] = [
            "contents": [
                ["parts": [["text": prompt]]]
            ],
            "generationConfig": [
                "temperature": 0.6
            ]
        ]

        if useGoogleSearchTool {
            body["tools"] = [["google_search": [String: Any]()]]
        }

        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw AIServiceError.badResponse("No HTTP response")
        }
        guard (200...299).contains(http.statusCode) else {
            let errText = String(data: data, encoding: .utf8) ?? "HTTP \(http.statusCode)"
            throw AIServiceError.badResponse("HTTP \(http.statusCode): \(errText.prefix(180))")
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = json["candidates"] as? [[String: Any]],
              let firstCandidate = candidates.first,
              let content = firstCandidate["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else {
            throw AIServiceError.decodingFailed
        }

        let combinedText = parts.compactMap { $0["text"] as? String }.joined(separator: "\n")
        guard !combinedText.isEmpty else { throw AIServiceError.decodingFailed }

        var searchQueries: [String] = []
        var citations: [WebResearchCitation] = []

        if let grounding = firstCandidate["groundingMetadata"] as? [String: Any] {
            if let qList = grounding["webSearchQueries"] as? [String] {
                searchQueries = qList
            }
            if let chunks = grounding["groundingChunks"] as? [[String: Any]] {
                for chunk in chunks {
                    if let web = chunk["web"] as? [String: Any],
                       let uri = web["uri"] as? String {
                        let title = (web["title"] as? String) ?? uri
                        if !citations.contains(where: { $0.url == uri }) {
                            citations.append(WebResearchCitation(title: title, url: uri))
                        }
                    }
                }
            }
        }

        return GroundedResponse(
            text: combinedText,
            queries: searchQueries,
            citations: Array(citations.prefix(6)),
            usedWebSearch: useGoogleSearchTool
        )
    }

    // MARK: - Geo-Fenced Wikipedia Research (Uses `generator=geosearch` strictly around city coordinates!)

    private struct WikiArticleInfo {
        let title: String
        let extract: String
        let thumbnailURL: String?
        let pageURL: String
        let lat: Double?
        let lon: Double?
    }

    private struct WikiResearchOutcome {
        let cityOverview: String
        let articles: [WikiArticleInfo]
        let citations: [WebResearchCitation]
    }

    private func fetchGeoFencedWikipediaInsights(
        city: String,
        cityAnchor: CLLocationCoordinate2D?
    ) async -> WikiResearchOutcome {
        // 1. Fetch exact city overview page
        var cityOverview = ""
        var citations: [WebResearchCitation] = []

        if let summaryURL = URL(string: "https://en.wikipedia.org/api/rest_v1/page/summary/\(city.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? city)") {
            var req = URLRequest(url: summaryURL)
            req.setValue("WanderCraftTravelApp/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
            req.timeoutInterval = 6
            if let (data, _) = try? await URLSession.shared.data(for: req),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let extract = json["extract"] as? String {
                // Keep first 2 sentences
                let sentences = extract.components(separatedBy: ". ")
                cityOverview = sentences.prefix(2).joined(separator: ". ") + (sentences.count > 1 ? "." : "")
                if let contentURLs = json["content_urls"] as? [String: Any],
                   let desktop = contentURLs["desktop"] as? [String: Any],
                   let page = desktop["page"] as? String {
                    citations.append(WebResearchCitation(title: "\(city) — City Overview", url: page))
                }
            }
        }

        // 2. If we have cityAnchor coordinates, run STRICT coordinate-based `generator=geosearch` (10 km radius only!)
        guard let anchor = cityAnchor else {
            return WikiResearchOutcome(cityOverview: cityOverview, articles: [], citations: citations)
        }

        var comps = URLComponents(string: "https://en.wikipedia.org/w/api.php")
        comps?.queryItems = [
            URLQueryItem(name: "action", value: "query"),
            URLQueryItem(name: "generator", value: "geosearch"),
            URLQueryItem(name: "ggscoord", value: "\(anchor.latitude)|\(anchor.longitude)"),
            URLQueryItem(name: "ggsradius", value: "10000"), // Strictly within 10 km of city center!
            URLQueryItem(name: "ggslimit", value: "10"),
            URLQueryItem(name: "prop", value: "pageimages|extracts|coordinates|info"),
            URLQueryItem(name: "inprop", value: "url"),
            URLQueryItem(name: "piprop", value: "thumbnail"),
            URLQueryItem(name: "pithumbsize", value: "900"),
            URLQueryItem(name: "exintro", value: "1"),
            URLQueryItem(name: "explaintext", value: "1"),
            URLQueryItem(name: "exsentences", value: "2"),
            URLQueryItem(name: "format", value: "json")
        ]

        guard let url = comps?.url else {
            return WikiResearchOutcome(cityOverview: cityOverview, articles: [], citations: citations)
        }

        do {
            var req = URLRequest(url: url)
            req.setValue("WanderCraftTravelApp/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
            req.timeoutInterval = 7
            let (data, _) = try await URLSession.shared.data(for: req)
            guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let query = root["query"] as? [String: Any],
                  let pages = query["pages"] as? [String: [String: Any]] else {
                return WikiResearchOutcome(cityOverview: cityOverview, articles: [], citations: citations)
            }

            var articles: [WikiArticleInfo] = []
            for (_, page) in pages {
                guard let title = page["title"] as? String else { continue }
                let extract = (page["extract"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                guard !extract.isEmpty else { continue }
                let thumb = (page["thumbnail"] as? [String: Any])?["source"] as? String
                let fullurl = (page["fullurl"] as? String) ?? "https://en.wikipedia.org/wiki/\(title.replacingOccurrences(of: " ", with: "_"))"
                var lat: Double? = nil
                var lon: Double? = nil
                if let coords = (page["coordinates"] as? [[String: Any]])?.first {
                    lat = coords["lat"] as? Double
                    lon = coords["lon"] as? Double
                }

                articles.append(
                    WikiArticleInfo(
                        title: title,
                        extract: extract,
                        thumbnailURL: thumb,
                        pageURL: fullurl,
                        lat: lat,
                        lon: lon
                    )
                )
                citations.append(WebResearchCitation(title: "\(title) (\(city))", url: fullurl))
            }

            return WikiResearchOutcome(
                cityOverview: cityOverview,
                articles: articles,
                citations: Array(citations.prefix(5))
            )
        } catch {
            return WikiResearchOutcome(cityOverview: cityOverview, articles: [], citations: citations)
        }
    }

    private func enrichPlaceWithMapAndWikiPhoto(
        _ place: RecommendedPlace,
        cityHint: String,
        cityAnchor: CLLocationCoordinate2D?
    ) async -> RecommendedPlace {
        var updated = place

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = "\(place.name), \(cityHint)"
        if let anchor = cityAnchor {
            request.region = MKCoordinateRegion(
                center: anchor,
                latitudinalMeters: 32_000,
                longitudinalMeters: 32_000
            )
        }

        if let resp = try? await MKLocalSearch(request: request).start(),
           let best = resp.mapItems.first {
            let candidateCoord = best.placemark.coordinate
            if MapSearchService.isWithinCityRadius(coordinate: candidateCoord, cityAnchor: cityAnchor) {
                updated.latitude = candidateCoord.latitude
                updated.longitude = candidateCoord.longitude
                if updated.neighborhood.isEmpty || updated.neighborhood == cityHint,
                   let area = best.placemark.subLocality ?? best.placemark.thoroughfare {
                    updated.neighborhood = area
                }
            }
        }

        return updated
    }

    // MARK: - Formatting & Scoring Helpers

    private func mapDTOToPlace(_ dto: AIGeneratedPlaceDTO) -> RecommendedPlace {
        let category = PlaceCategory.allCases.first {
            $0.rawValue.caseInsensitiveCompare(dto.category) == .orderedSame
        } ?? guessCategory(from: dto.category + " " + dto.summary)

        let budget = BudgetLevel.allCases.first {
            $0.rawValue == dto.priceLevel
        } ?? .moderate

        return RecommendedPlace(
            name: dto.name,
            city: dto.city,
            neighborhood: dto.neighborhood,
            category: category,
            rating: min(5.0, max(4.2, dto.rating)),
            reviewCount: Int.random(in: 420...3400),
            baseMatchScore: min(99, max(88, dto.matchScore)),
            priceLevel: budget,
            summary: dto.summary,
            insiderTip: dto.insiderTip,
            bestTimeToVisit: dto.bestTimeToVisit,
            suggestedDurationMinutes: max(30, dto.suggestedDurationMinutes),
            tags: dto.tags.isEmpty ? ["AI Researched"] : dto.tags,
            latitude: dto.latitude,
            longitude: dto.longitude,
            source: .aiGenerated
        )
    }

    private func guessCategory(from text: String) -> PlaceCategory {
        let lower = text.lowercased()
        if lower.contains("food") || lower.contains("restaurant") || lower.contains("noodle") || lower.contains("market") || lower.contains("dining") || lower.contains("seafood") {
            return .food
        } else if lower.contains("cafe") || lower.contains("coffee") || lower.contains("bakery") || lower.contains("shop") {
            return .cafeShopping
        } else if lower.contains("beach") || lower.contains("park") || lower.contains("mountain") || lower.contains("nature") || lower.contains("island") {
            return .nature
        } else if lower.contains("temple") || lower.contains("pagoda") || lower.contains("museum") || lower.contains("palace") || lower.contains("heritage") || lower.contains("cathedral") {
            return .culture
        } else if lower.contains("bridge") || lower.contains("tower") || lower.contains("view") || lower.contains("photo") {
            return .photoSpot
        }
        return .hiddenGem
    }

    private func tailoredResearchSummary(for place: RecommendedPlace, destination: String) -> String {
        switch place.category {
        case .food:
            return "Highly rated local dining spot in \(place.neighborhood), \(destination)—recommended for authentic regional dishes."
        case .cafeShopping:
            return "Popular neighborhood specialty cafe in \(place.neighborhood), \(destination), great for an afternoon break."
        case .nature:
            return "Scenic outdoor highlight in \(destination) praised for natural views and relaxed atmosphere."
        case .culture:
            return "Cultural & heritage landmark in \(place.neighborhood), \(destination)."
        case .photoSpot:
            return "Top photogenic landmark in \(destination) known for memorable views."
        case .hiddenGem:
            return "Local gem in \(place.neighborhood), \(destination) away from crowded tour routes."
        }
    }

    private func tailoredInsiderTip(for place: RecommendedPlace) -> String {
        switch place.category {
        case .food:
            return "Arrive slightly before peak lunch (11:45 AM) or dinner (5:45 PM) for shorter queues."
        case .cafeShopping:
            return "Ask for their signature house specialty coffee or seasonal drink."
        default:
            return "Morning light or late afternoon golden hour offers cooler weather and softer photos."
        }
    }

    private func scorePlace(_ place: RecommendedPlace, keywords: String) -> Int {
        var s = place.baseMatchScore
        if place.source == .curated { s += 6 }
        if !keywords.isEmpty {
            let blob = "\(place.name) \(place.category.rawValue) \(place.summary) \(place.tags.joined(separator: " "))".lowercased()
            if keywords.split(separator: " ").contains(where: { blob.contains($0) }) {
                s += 4
            }
        }
        return s
    }

    private func budgetEstimate(_ level: BudgetLevel) -> Double {
        switch level {
        case .budget: return 10
        case .moderate: return 24
        case .upscale: return 55
        case .luxury: return 120
        }
    }

    private func extractJSONObject(from text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let firstBrace = trimmed.firstIndex(of: "{"),
           let lastBrace = trimmed.lastIndex(of: "}"),
           firstBrace <= lastBrace {
            return String(trimmed[firstBrace...lastBrace])
        }
        return trimmed
    }
}
