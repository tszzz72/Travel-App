import Foundation
import MapKit
import CoreLocation

struct DayRouteOptimizationOutcome {
    let optimizedStops: [ItineraryStop]
    let polylines: [MKPolyline]
    let distanceSavedKm: Double
}

@MainActor
final class RouteOptimizerService {
    static let shared = RouteOptimizerService()

    // MARK: - 1. Batch Resolve Dumped Place Names (Paste / Type List of Places!)

    func batchResolvePlaces(
        names: [String],
        city: String,
        curatedPool: [RecommendedPlace]
    ) async -> [RecommendedPlace] {
        let cityAnchor = await MapSearchService.shared.resolveCityAnchor(for: city)
        var resolved: [RecommendedPlace] = []

        for raw in names {
            let query = raw
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "•-*1234567890.) "))
            guard !query.isEmpty else { continue }

            // 1. Check curated pool in the target city first for rich photos & insider tips
            if let curatedMatch = curatedPool.first(where: {
                $0.city.caseInsensitiveCompare(city) == .orderedSame &&
                ($0.name.localizedCaseInsensitiveContains(query) || query.localizedCaseInsensitiveContains($0.name))
            }) {
                if !resolved.contains(where: { $0.name.caseInsensitiveCompare(curatedMatch.name) == .orderedSame }) {
                    resolved.append(curatedMatch)
                }
                continue
            }

            // 2. Geocode live via Apple MapKit strictly inside city radius
            if let mapHits = try? await MapSearchService.shared.searchPlaces(query: query, cityHint: city),
               let best = mapHits.first {
                if !resolved.contains(where: { $0.name.caseInsensitiveCompare(best.name) == .orderedSame }) {
                    var enriched = best
                    enriched.suggestedDurationMinutes = smartDefaultStayMinutes(for: enriched.category)
                    resolved.append(enriched)
                }
            } else if let anchor = cityAnchor {
                // Fallback custom pin near city center so user's typed item is never lost
                let fallback = RecommendedPlace(
                    name: query,
                    city: city,
                    neighborhood: city,
                    category: .hiddenGem,
                    rating: 4.7,
                    reviewCount: 180,
                    baseMatchScore: 94,
                    priceLevel: .moderate,
                    summary: "Added from your personal must-visit list in \(city).",
                    insiderTip: "Adjust stay duration anytime to ripple-update your schedule.",
                    bestTimeToVisit: "Flexible",
                    suggestedDurationMinutes: 75,
                    tags: ["My List"],
                    latitude: anchor.latitude + Double.random(in: -0.008...0.008),
                    longitude: anchor.longitude + Double.random(in: -0.008...0.008),
                    source: .custom
                )
                resolved.append(fallback)
            }
        }

        return resolved
    }

    // MARK: - 2. Multi-Day Spatial Clustering + Route & Stay-Time Optimization ("Dump All Places -> Optimize Whole Trip!")

    func clusterAndOptimizeWholeTrip(
        allStops: [ItineraryStop],
        destination: String,
        totalDays: Int,
        flightSchedule: FlightScheduleInput?,
        transportType: MKDirectionsTransportType = .automobile
    ) async -> (stops: [ItineraryStop], savedKm: Double) {
        let visitStops = allStops.filter { $0.place.source != .flight }
        guard !visitStops.isEmpty else { return (allStops, 0) }

        let beforeKm = totalPathDistanceKm(of: visitStops)
        let cityAnchor = await MapSearchService.shared.resolveCityAnchor(for: destination)

        // Compute relative time budget weights per day (respecting arrival Day 1 & departure Final Day)
        var dayWeights: [Double] = []
        for d in 1...max(1, totalDays) {
            let startMin = dayStartMinutes(day: d, totalDays: totalDays, flight: flightSchedule)
            let endMin = dayEndCutoffMinutes(day: d, totalDays: totalDays, flight: flightSchedule)
            let usableHours = max(0.0, Double(endMin - startMin) / 60.0)
            dayWeights.append(usableHours)
        }
        let weightSum = max(0.1, dayWeights.reduce(0, +))

        // Determine target stop counts per day proportional to usable hours
        var quotas = dayWeights.map { Int(round((Double(visitStops.count) * $0) / weightSum)) }
        while quotas.reduce(0, +) < visitStops.count {
            if let idx = quotas.indices.max(by: { dayWeights[$0] < dayWeights[$1] }) {
                quotas[idx] += 1
            }
        }
        while quotas.reduce(0, +) > visitStops.count {
            if let idx = quotas.indices.filter({ quotas[$0] > 0 }).max(by: { quotas[$0] < quotas[$1] }) {
                quotas[idx] -= 1
            }
        }

        // Spatial Clustering: Seed-and-grow nearest geographic clusters so each day covers one coherent neighborhood!
        var unassigned = visitStops
        var dayBuckets: [[ItineraryStop]] = Array(repeating: [], count: max(1, totalDays))

        // Sort unassigned from North-West to South-East for clean deterministic geographic seeds
        unassigned.sort {
            ($0.place.latitude - $0.place.longitude * 0.5) > ($1.place.latitude - $1.place.longitude * 0.5)
        }

        for dayIdx in 0..<max(1, totalDays) {
            let quota = quotas[dayIdx]
            guard quota > 0, !unassigned.isEmpty else { continue }

            // Pick seed furthest from overall centroid (or first remaining sorted spot)
            let seed = unassigned.removeFirst()
            var cluster: [ItineraryStop] = [seed]

            while cluster.count < quota && !unassigned.isEmpty {
                // Centroid of current day's cluster
                let avgLat = cluster.map(\.place.latitude).reduce(0, +) / Double(cluster.count)
                let avgLon = cluster.map(\.place.longitude).reduce(0, +) / Double(cluster.count)
                let centroid = CLLocation(latitude: avgLat, longitude: avgLon)

                let nearestIdx = unassigned.indices.min { a, b in
                    let locA = CLLocation(latitude: unassigned[a].place.latitude, longitude: unassigned[a].place.longitude)
                    let locB = CLLocation(latitude: unassigned[b].place.latitude, longitude: unassigned[b].place.longitude)
                    return locA.distance(from: centroid) < locB.distance(from: centroid)
                }!
                cluster.append(unassigned.remove(at: nearestIdx))
            }
            dayBuckets[dayIdx] = cluster
        }

        // Append any leftover stops to the last non-empty day
        if !unassigned.isEmpty {
            dayBuckets[max(0, totalDays - 1)].append(contentsOf: unassigned)
        }

        // Optimize route order & ripple stay durations inside every single day!
        var finalAllStops: [ItineraryStop] = []
        var afterKm: Double = 0

        for dayIdx in 0..<max(1, totalDays) {
            let dayNum = dayIdx + 1
            var dayList = dayBuckets[dayIdx].map { stop -> ItineraryStop in
                var copy = stop
                copy.dayNumber = dayNum
                if copy.stayDurationMinutes == nil {
                    copy.stayDurationMinutes = smartDefaultStayMinutes(for: copy.place.category)
                }
                return copy
            }

            // Re-attach flight arrival/departure milestone cards if flight schedule is active
            if let flight = flightSchedule, flight.includeFlights {
                if dayNum == 1 {
                    if let existingArr = allStops.first(where: { $0.place.source == .flight && $0.dayNumber == 1 }) {
                        dayList.insert(existingArr, at: 0)
                    } else if let anchor = cityAnchor {
                        dayList.insert(makeFlightMilestone(isArrival: true, city: destination, day: 1, anchor: anchor, flight: flight), at: 0)
                    }
                }
                if dayNum == totalDays {
                    if let existingDep = allStops.last(where: { $0.place.source == .flight && $0.dayNumber == totalDays }) {
                        dayList.append(existingDep)
                    } else if let anchor = cityAnchor {
                        dayList.append(makeFlightMilestone(isArrival: false, city: destination, day: totalDays, anchor: anchor, flight: flight))
                    }
                }
            }

            let startMins = dayStartMinutes(day: dayNum, totalDays: totalDays, flight: flightSchedule)
            let outcome = await optimizeSingleDay(
                stops: dayList,
                dayNumber: dayNum,
                dayStartMinutes: startMins,
                transportType: transportType
            )
            finalAllStops.append(contentsOf: outcome.optimizedStops)
            afterKm += totalPathDistanceKm(of: outcome.optimizedStops.filter { $0.place.source != .flight })
        }

        return (finalAllStops, max(0, beforeKm - afterKm))
    }

    // MARK: - 3. Single-Day 2-Opt Shortest Smooth Path + MKDirections + Stay Duration Ripple

    func optimizeSingleDay(
        stops: [ItineraryStop],
        dayNumber: Int,
        dayStartMinutes: Int = 9 * 60 + 0,
        transportType: MKDirectionsTransportType = .automobile
    ) async -> DayRouteOptimizationOutcome {
        let leadingFlights = stops.filter { $0.place.source == .flight && !$0.place.name.hasPrefix("Head to Airport") }
        let trailingFlights = stops.filter { $0.place.source == .flight && $0.place.name.hasPrefix("Head to Airport") }
        var visitable = stops.filter { $0.place.source != .flight }

        let beforeKm = totalPathDistanceKm(of: visitable)

        if visitable.count > 2 {
            visitable = solveShortestPath2Opt(visitable)
        }

        for i in visitable.indices {
            visitable[i].dayNumber = dayNumber
            if visitable[i].stayDurationMinutes == nil {
                visitable[i].stayDurationMinutes = smartDefaultStayMinutes(for: visitable[i].place.category)
            }
        }

        let afterKm = totalPathDistanceKm(of: visitable)
        let combined = leadingFlights + visitable + trailingFlights

        let timed = await recalculateDayTimings(
            stops: combined,
            dayStartMinutes: dayStartMinutes,
            transportType: transportType
        )

        return DayRouteOptimizationOutcome(
            optimizedStops: timed.stops,
            polylines: timed.polylines,
            distanceSavedKm: max(0, beforeKm - afterKm)
        )
    }

    // MARK: - 4. Funliday Ripple Stay-Time & Real Street Route Calculator

    func recalculateDayTimings(
        stops: [ItineraryStop],
        dayStartMinutes: Int = 9 * 60 + 0,
        transportType: MKDirectionsTransportType = .automobile
    ) async -> (stops: [ItineraryStop], polylines: [MKPolyline]) {
        guard !stops.isEmpty else { return ([], []) }

        var updated = stops
        var polylines: [MKPolyline] = []

        // Calculate real MKDirections travel time, distance & street polylines between consecutive non-flight stops
        let visitIndices = updated.indices.filter { updated[$0].place.source != .flight }

        for idxPos in 0..<visitIndices.count {
            let currentIdx = visitIndices[idxPos]
            if idxPos + 1 < visitIndices.count {
                let nextIdx = visitIndices[idxPos + 1]
                let fromCoord = updated[currentIdx].place.coordinate
                let toCoord = updated[nextIdx].place.coordinate

                let leg = await computeStreetLeg(from: fromCoord, to: toCoord, transportType: transportType)
                updated[currentIdx].travelMinutesToNext = leg.minutes
                updated[currentIdx].travelDistanceKmToNext = leg.distanceKm
                if let poly = leg.polyline {
                    polylines.append(poly)
                }
            } else {
                updated[currentIdx].travelMinutesToNext = nil
                updated[currentIdx].travelDistanceKmToNext = nil
            }
        }

        // Ripple arrival & departure timestamps across every visitable stop based on stayDurationMinutes + travelMinutesToNext!
        var clockMinutes = dayStartMinutes
        for idxPos in 0..<visitIndices.count {
            let i = visitIndices[idxPos]
            // Round to nearest 5 minutes for clean readable itinerary timestamps
            let roundedStart = ((clockMinutes + 4) / 5) * 5
            let stay = updated[i].effectiveStayMinutes
            let departMinutes = roundedStart + stay

            updated[i].startTime = FlightScheduleInput.formatMinutes(roundedStart)
            updated[i].endTime = FlightScheduleInput.formatMinutes(departMinutes)
            if updated[i].stayDurationMinutes == nil {
                updated[i].stayDurationMinutes = stay
            }

            let transit = updated[i].travelMinutesToNext ?? 15
            clockMinutes = departMinutes + transit
        }

        return (updated, polylines)
    }

    // MARK: - Multi-Start Nearest Neighbor + 2-Opt Uncrossing TSP Solver

    private func solveShortestPath2Opt(_ items: [ItineraryStop]) -> [ItineraryStop] {
        guard items.count > 2 else { return items }

        var bestRoute = items
        var bestDist = totalPathDistanceKm(of: items)

        // Multi-start Nearest Neighbor from every candidate starting node
        for startIdx in items.indices {
            var remaining = items
            var candidate: [ItineraryStop] = [remaining.remove(at: startIdx)]

            while !remaining.isEmpty {
                let last = candidate.last!
                let nextIdx = remaining.indices.min { a, b in
                    distanceKm(last, remaining[a]) < distanceKm(last, remaining[b])
                }!
                candidate.append(remaining.remove(at: nextIdx))
            }

            // 2-Opt local search refinement to uncross any intersecting edges
            var improved = true
            var passes = 0
            while improved && passes < 20 {
                improved = false
                passes += 1
                for i in 0..<(candidate.count - 1) {
                    for k in (i + 1)..<candidate.count {
                        var reversedSlice = candidate
                        reversedSlice[(i)...(k)].reverse()
                        let newDist = totalPathDistanceKm(of: reversedSlice)
                        if newDist + 0.01 < totalPathDistanceKm(of: candidate) {
                            candidate = reversedSlice
                            improved = true
                        }
                    }
                }
            }

            let d = totalPathDistanceKm(of: candidate)
            if d < bestDist {
                bestDist = d
                bestRoute = candidate
            }
        }

        return bestRoute
    }

    private func computeStreetLeg(
        from: CLLocationCoordinate2D,
        to: CLLocationCoordinate2D,
        transportType: MKDirectionsTransportType
    ) async -> (minutes: Int, distanceKm: Double, polyline: MKPolyline?) {
        let req = MKDirections.Request()
        req.source = MKMapItem(placemark: MKPlacemark(coordinate: from))
        req.destination = MKMapItem(placemark: MKPlacemark(coordinate: to))
        req.transportType = transportType

        if let resp = try? await MKDirections(request: req).calculate(),
           let route = resp.routes.first {
            let mins = max(3, Int(round(route.expectedTravelTime / 60.0)))
            let km = route.distance / 1000.0
            return (mins, km, route.polyline)
        }

        // Fast Haversine road-factor fallback (1.3x straight-line distance)
        let locA = CLLocation(latitude: from.latitude, longitude: from.longitude)
        let locB = CLLocation(latitude: to.latitude, longitude: to.longitude)
        let roadKm = max(0.2, (locA.distance(from: locB) / 1000.0) * 1.3)
        let speedKmPerMin = (transportType == .walking) ? 0.075 : 0.42 // ~4.5 km/h walk or ~25 km/h city drive
        let mins = max(4, Int(round(roadKm / speedKmPerMin)))
        var coords = [from, to]
        let fallbackLine = MKPolyline(coordinates: &coords, count: 2)
        return (mins, roadKm, fallbackLine)
    }

    func smartDefaultStayMinutes(for category: PlaceCategory) -> Int {
        switch category {
        case .food: return 75
        case .cafeShopping: return 50
        case .photoSpot: return 60
        case .hiddenGem: return 75
        case .culture: return 90
        case .nature: return 90
        }
    }

    func dayStartMinutes(day: Int, totalDays: Int, flight: FlightScheduleInput?) -> Int {
        if day == 1, let flight, flight.includeFlights {
            return flight.day1ReadyMinutes
        }
        return 9 * 60 + 0 // 09:00 AM default start
    }

    private func dayEndCutoffMinutes(day: Int, totalDays: Int, flight: FlightScheduleInput?) -> Int {
        if day == totalDays, let flight, flight.includeFlights {
            return flight.lastDayWrapUpMinutes
        }
        return 21 * 60 + 0 // 09:00 PM
    }

    private func distanceKm(_ a: ItineraryStop, _ b: ItineraryStop) -> Double {
        let locA = CLLocation(latitude: a.place.latitude, longitude: a.place.longitude)
        let locB = CLLocation(latitude: b.place.latitude, longitude: b.place.longitude)
        return locA.distance(from: locB) / 1000.0
    }

    private func totalPathDistanceKm(of stops: [ItineraryStop]) -> Double {
        guard stops.count > 1 else { return 0 }
        var sum = 0.0
        for i in 0..<(stops.count - 1) {
            sum += distanceKm(stops[i], stops[i + 1])
        }
        return sum
    }

    private func makeFlightMilestone(
        isArrival: Bool,
        city: String,
        day: Int,
        anchor: CLLocationCoordinate2D,
        flight: FlightScheduleInput
    ) -> ItineraryStop {
        let code = (isArrival ? flight.arrivalFlightNumber : flight.departureFlightNumber)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let timeStr = isArrival ? flight.formattedArrivalTime : flight.formattedLastDayCutoffTime
        let title = isArrival
            ? (code.isEmpty ? "Arrive in \(city)" : "Flight \(code) Lands in \(city)")
            : "Head to Airport · \(code.isEmpty ? flight.formattedDepartureTime : "\(code) (\(flight.formattedDepartureTime))")"

        let place = RecommendedPlace(
            name: title,
            city: city,
            neighborhood: "\(city) Airport",
            category: .hiddenGem,
            rating: 5.0,
            reviewCount: 1,
            baseMatchScore: 99,
            priceLevel: .budget,
            summary: isArrival
                ? "Touchdown \(flight.formattedArrivalTime) → Ready to explore at \(flight.formattedDay1StartTime)"
                : "Leave by \(flight.formattedLastDayCutoffTime) for \(flight.formattedDepartureTime) takeoff",
            insiderTip: "",
            bestTimeToVisit: timeStr,
            suggestedDurationMinutes: isArrival ? 90 : 180,
            tags: ["Flight"],
            latitude: anchor.latitude,
            longitude: anchor.longitude,
            source: .flight
        )
        return ItineraryStop(
            place: place,
            dayNumber: day,
            startTime: timeStr,
            customNotes: place.summary,
            estimatedCost: 0,
            isMustVisit: true
        )
    }
}
