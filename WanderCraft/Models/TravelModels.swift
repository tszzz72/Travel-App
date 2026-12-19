import Foundation
import CoreLocation
import SwiftUI

enum PlaceCategory: String, CaseIterable, Codable, Identifiable {
    case food = "Food & Dining"
    case photoSpot = "Photo Spots"
    case hiddenGem = "Hidden Gems"
    case culture = "Culture & Art"
    case nature = "Nature & Views"
    case cafeShopping = "Cafes & Shops"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .food: return "fork.knife"
        case .photoSpot: return "camera.aperture"
        case .hiddenGem: return "sparkles"
        case .culture: return "building.columns.fill"
        case .nature: return "leaf.fill"
        case .cafeShopping: return "cup.and.saucer.fill"
        }
    }

    var accentColor: Color {
        switch self {
        case .food: return Color(red: 0.90, green: 0.45, blue: 0.20)
        case .photoSpot: return Color(red: 0.88, green: 0.34, blue: 0.52)
        case .hiddenGem: return Color(red: 0.48, green: 0.35, blue: 0.86)
        case .culture: return Color(red: 0.26, green: 0.36, blue: 0.78)
        case .nature: return Color(red: 0.16, green: 0.60, blue: 0.52)
        case .cafeShopping: return Color(red: 0.58, green: 0.41, blue: 0.28)
        }
    }

    var fallbackPhotoURL: String {
        switch self {
        case .food:
            return "https://images.unsplash.com/photo-1554502078-ef0fc409efce?auto=format&fit=crop&w=900&q=80"
        case .photoSpot:
            return "https://images.unsplash.com/photo-1503899036084-c55cdd92da26?auto=format&fit=crop&w=900&q=80"
        case .hiddenGem:
            return "https://images.unsplash.com/photo-1493976040374-85c8e12f0c0e?auto=format&fit=crop&w=900&q=80"
        case .culture:
            return "https://images.unsplash.com/photo-1528360983277-13d401cdc186?auto=format&fit=crop&w=900&q=80"
        case .nature:
            return "https://images.unsplash.com/photo-1522383225653-ed111181a951?auto=format&fit=crop&w=900&q=80"
        case .cafeShopping:
            return "https://images.unsplash.com/photo-1509042239860-f550ce710b93?auto=format&fit=crop&w=900&q=80"
        }
    }

    var bestDefaultTimeSlot: String {
        switch self {
        case .food: return "12:30 PM"
        case .photoSpot: return "05:00 PM"
        case .hiddenGem: return "03:30 PM"
        case .culture: return "10:00 AM"
        case .nature: return "09:00 AM"
        case .cafeShopping: return "02:00 PM"
        }
    }
}

enum TravelPace: String, CaseIterable, Codable, Identifiable {
    case relaxed = "Relaxed (2-3 stops/day)"
    case balanced = "Balanced (4 stops/day)"
    case packed = "Packed (5+ stops/day)"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .relaxed: return "Relaxed"
        case .balanced: return "Balanced"
        case .packed: return "Packed"
        }
    }
}

enum BudgetLevel: String, CaseIterable, Codable, Identifiable {
    case budget = "$"
    case moderate = "$$"
    case upscale = "$$$"
    case luxury = "$$$$"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .budget: return "$ · Budget"
        case .moderate: return "$$ · Moderate"
        case .upscale: return "$$$ · Upscale"
        case .luxury: return "$$$$ · Luxury"
        }
    }
}

enum PlaceSource: String, Codable {
    case curated = "Editor's Pick"
    case mapKit = "Apple Maps"
    case aiGenerated = "AI Curated"
    case flight = "Flight Schedule"
    case custom = "Custom"
}

struct FlightLookupInfo: Codable, Hashable {
    var flightIATA: String
    var airlineName: String
    var originIATA: String
    var originCity: String
    var destinationIATA: String
    var destinationCity: String
    var departureMinutes: Int
    var arrivalMinutes: Int
    var terminalAndGate: String?
    var statusLabel: String
    var lookupSource: String
    var suggestedPairFlight: String? = nil

    var formattedDeparture: String {
        FlightScheduleInput.formatMinutes(departureMinutes)
    }

    var formattedArrival: String {
        FlightScheduleInput.formatMinutes(arrivalMinutes)
    }

    var routeBadge: String {
        "\(originIATA) → \(destinationIATA)"
    }
}

struct FlightScheduleInput: Codable, Hashable {
    var includeFlights: Bool = true
    var arrivalFlightNumber: String = "UO558"
    var arrivalTimeMinutesFromMidnight: Int = 8 * 60 + 55    // 08:55 AM landing (HKG -> DAD)
    var arrivalLookupInfo: FlightLookupInfo? = nil
    var departureFlightNumber: String = "UO553"
    var departureTimeMinutesFromMidnight: Int = 18 * 60 + 5  // 06:05 PM takeoff (DAD -> HKG)
    var departureLookupInfo: FlightLookupInfo? = nil

    /// Buffer ~90 mins after landing for immigration, luggage & hotel bag drop
    var day1ReadyMinutes: Int {
        min(23 * 60, arrivalTimeMinutesFromMidnight + 90)
    }

    /// Leave for airport ~180 mins (3 hrs) before international flight departure
    var lastDayWrapUpMinutes: Int {
        max(6 * 60, departureTimeMinutesFromMidnight - 180)
    }

    static func formatMinutes(_ totalMinutes: Int) -> String {
        let clamped = ((totalMinutes % 1440) + 1440) % 1440
        let hour24 = clamped / 60
        let min = clamped % 60
        let period = hour24 >= 12 ? "PM" : "AM"
        let hour12 = hour24 == 0 ? 12 : (hour24 > 12 ? hour24 - 12 : hour24)
        return String(format: "%02d:%02d %@", hour12, min, period)
    }

    var formattedArrivalTime: String {
        Self.formatMinutes(arrivalTimeMinutesFromMidnight)
    }

    var formattedDay1StartTime: String {
        Self.formatMinutes(day1ReadyMinutes)
    }

    var formattedDepartureTime: String {
        Self.formatMinutes(departureTimeMinutesFromMidnight)
    }

    var formattedLastDayCutoffTime: String {
        Self.formatMinutes(lastDayWrapUpMinutes)
    }
}

struct WebResearchCitation: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var url: String
}

struct AIResearchPlanResult: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var destination: String
    var days: Int
    var vibeSummary: String
    var researchTakeaway: String
    var flightInfo: FlightScheduleInput? = nil
    var searchQueriesUsed: [String]
    var citations: [WebResearchCitation]
    var usedGeminiWebGrounding: Bool
    var aiEngineLabel: String? = nil
    var stops: [ItineraryStop]
    var backupSuggestions: [RecommendedPlace]

    var mustEatStops: [ItineraryStop] {
        stops.filter { $0.place.source != .flight && ($0.place.category == .food || $0.place.category == .cafeShopping) }
    }

    var mustPlayStops: [ItineraryStop] {
        stops.filter { $0.place.source != .flight && $0.place.category != .food && $0.place.category != .cafeShopping }
    }
}

struct RecommendedPlace: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var city: String
    var neighborhood: String
    var category: PlaceCategory
    var rating: Double
    var reviewCount: Int
    var baseMatchScore: Int // 80 - 99
    var priceLevel: BudgetLevel
    var summary: String
    var insiderTip: String
    var bestTimeToVisit: String
    var suggestedDurationMinutes: Int
    var tags: [String]
    var latitude: Double
    var longitude: Double
    var source: PlaceSource
    var imageURL: String? = nil

    var resolvedPhotoURL: String {
        if let imageURL, !imageURL.isEmpty {
            return imageURL
        }
        return category.fallbackPhotoURL
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var formattedDuration: String {
        if suggestedDurationMinutes >= 60 {
            let hrs = Double(suggestedDurationMinutes) / 60.0
            return String(format: hrs.truncatingRemainder(dividingBy: 1) == 0 ? "%.0f hr" : "%.1f hrs", hrs)
        }
        return "\(suggestedDurationMinutes) min"
    }
}

struct ItineraryStop: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var place: RecommendedPlace
    var dayNumber: Int
    var startTime: String
    var endTime: String? = nil
    var stayDurationMinutes: Int? = nil
    var travelMinutesToNext: Int? = nil
    var travelDistanceKmToNext: Double? = nil
    var customNotes: String
    var estimatedCost: Double
    var isMustVisit: Bool
    var isCompleted: Bool = false

    var effectiveStayMinutes: Int {
        stayDurationMinutes ?? max(30, place.suggestedDurationMinutes)
    }

    var formattedStayDuration: String {
        let mins = effectiveStayMinutes
        if mins >= 60 {
            let h = mins / 60
            let m = mins % 60
            return m == 0 ? "\(h) hr" : "\(h)h \(m)m"
        }
        return "\(mins) min"
    }

    var formattedTimeWindow: String {
        if let endTime, !endTime.isEmpty {
            return "\(startTime) – \(endTime)"
        }
        return startTime
    }
}

struct TripBuddy: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var email: String = ""
    var avatarURL: String? = nil
    var colorHex: String = "sky"
    var isOwner: Bool = false
    var joinedAt: Date = Date()

    var initials: String {
        let parts = name.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: " ")
        if parts.count >= 2 {
            return "\(parts[0].prefix(1))\(parts[1].prefix(1))".uppercased()
        }
        let clean = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(2)).uppercased()
        return clean.isEmpty ? "FR" : clean
    }

    var accentColor: Color {
        switch colorHex {
        case "mint": return Color(red: 0.16, green: 0.72, blue: 0.46)
        case "coral": return Color(red: 0.93, green: 0.39, blue: 0.42)
        case "lavender": return Color(red: 0.56, green: 0.42, blue: 0.92)
        case "amber": return Color(red: 0.92, green: 0.56, blue: 0.14)
        case "obsidian": return Color(red: 0.08, green: 0.09, blue: 0.13)
        default: return Color(red: 0.11, green: 0.62, blue: 0.96) // sky
        }
    }
}

enum ExpenseCategory: String, CaseIterable, Codable, Identifiable {
    case food = "Food & Drinks"
    case transport = "Transport"
    case stay = "Hotel & Stay"
    case activities = "Tickets & Play"
    case shopping = "Shopping & Misc"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .food: return "fork.knife"
        case .transport: return "car.fill"
        case .stay: return "bed.double.fill"
        case .activities: return "ticket.fill"
        case .shopping: return "bag.fill"
        }
    }

    var tint: Color {
        switch self {
        case .food: return .orange
        case .transport: return .blue
        case .stay: return .indigo
        case .activities: return .teal
        case .shopping: return .pink
        }
    }
}

struct TripExpense: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var amount: Double
    var category: ExpenseCategory = .food
    var paidByBuddyID: UUID
    var participantBuddyIDs: [UUID]
    var dayNumber: Int? = nil
    var createdAt: Date = Date()
}

struct ExpenseSettlementTransfer: Identifiable, Hashable {
    let id = UUID()
    let fromBuddy: TripBuddy
    let toBuddy: TripBuddy
    let amount: Double
}

struct Trip: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var destinationCity: String
    var startDate: Date
    var totalDays: Int
    var coverSymbol: String
    var coverThemeHex: String
    var notes: String
    var flightSchedule: FlightScheduleInput? = nil
    var stops: [ItineraryStop]

    // v0.8.0: Friends Co-Editing & Expense Splitting
    var buddies: [TripBuddy] = []
    var expenses: [TripExpense] = []
    var currencySymbol: String = "$"
    var inviteCode: String? = nil
    var isCloudShared: Bool = false
    var syncRevision: Int = 0
    var lastSyncedAt: Date? = nil
    var lastUpdatedBy: String? = nil

    init(
        id: UUID = UUID(),
        title: String,
        destinationCity: String,
        startDate: Date,
        totalDays: Int,
        coverSymbol: String,
        coverThemeHex: String,
        notes: String,
        flightSchedule: FlightScheduleInput? = nil,
        stops: [ItineraryStop],
        buddies: [TripBuddy] = [],
        expenses: [TripExpense] = [],
        currencySymbol: String = "$",
        inviteCode: String? = nil,
        isCloudShared: Bool = false,
        syncRevision: Int = 0,
        lastSyncedAt: Date? = nil,
        lastUpdatedBy: String? = nil
    ) {
        self.id = id
        self.title = title
        self.destinationCity = destinationCity
        self.startDate = startDate
        self.totalDays = totalDays
        self.coverSymbol = coverSymbol
        self.coverThemeHex = coverThemeHex
        self.notes = notes
        self.flightSchedule = flightSchedule
        self.stops = stops
        self.buddies = buddies
        self.expenses = expenses
        self.currencySymbol = currencySymbol
        self.inviteCode = inviteCode
        self.isCloudShared = isCloudShared
        self.syncRevision = syncRevision
        self.lastSyncedAt = lastSyncedAt
        self.lastUpdatedBy = lastUpdatedBy
    }

    enum CodingKeys: String, CodingKey {
        case id, title, destinationCity, startDate, totalDays, coverSymbol, coverThemeHex, notes
        case flightSchedule, stops, buddies, expenses, currencySymbol, inviteCode
        case isCloudShared, syncRevision, lastSyncedAt, lastUpdatedBy
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decode(String.self, forKey: .title)
        destinationCity = try c.decode(String.self, forKey: .destinationCity)
        startDate = try c.decode(Date.self, forKey: .startDate)
        totalDays = try c.decode(Int.self, forKey: .totalDays)
        coverSymbol = try c.decodeIfPresent(String.self, forKey: .coverSymbol) ?? "airplane.departure"
        coverThemeHex = try c.decodeIfPresent(String.self, forKey: .coverThemeHex) ?? "obsidian"
        notes = try c.decodeIfPresent(String.self, forKey: .notes) ?? ""
        flightSchedule = try c.decodeIfPresent(FlightScheduleInput.self, forKey: .flightSchedule)
        stops = try c.decodeIfPresent([ItineraryStop].self, forKey: .stops) ?? []
        buddies = try c.decodeIfPresent([TripBuddy].self, forKey: .buddies) ?? []
        expenses = try c.decodeIfPresent([TripExpense].self, forKey: .expenses) ?? []
        currencySymbol = try c.decodeIfPresent(String.self, forKey: .currencySymbol) ?? "$"
        inviteCode = try c.decodeIfPresent(String.self, forKey: .inviteCode)
        isCloudShared = try c.decodeIfPresent(Bool.self, forKey: .isCloudShared) ?? false
        syncRevision = try c.decodeIfPresent(Int.self, forKey: .syncRevision) ?? 0
        lastSyncedAt = try c.decodeIfPresent(Date.self, forKey: .lastSyncedAt)
        lastUpdatedBy = try c.decodeIfPresent(String.self, forKey: .lastUpdatedBy)
    }

    func stops(forDay day: Int) -> [ItineraryStop] {
        stops.filter { $0.dayNumber == day }
    }

    func formattedDate(forDay day: Int) -> String {
        let date = Calendar.current.date(byAdding: .day, value: max(0, day - 1), to: startDate) ?? startDate
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d · EEEE"
        return formatter.string(from: date)
    }

    var totalEstimatedBudget: Double {
        stops.reduce(0) { $0 + $1.estimatedCost }
    }

    var totalLoggedExpenses: Double {
        expenses.reduce(0) { $0 + $1.amount }
    }

    var travelerCount: Int {
        max(1, buddies.count)
    }

    var perPersonEstimatedBudget: Double {
        totalEstimatedBudget / Double(travelerCount)
    }

    var perPersonLoggedExpense: Double {
        totalLoggedExpenses / Double(travelerCount)
    }

    /// Net balance per buddy: positive means others owe them; negative means they owe others.
    func netBalance(for buddyID: UUID) -> Double {
        var balance: Double = 0
        for exp in expenses {
            if exp.paidByBuddyID == buddyID {
                balance += exp.amount
            }
            let splitPool = exp.participantBuddyIDs.isEmpty ? buddies.map(\.id) : exp.participantBuddyIDs
            if splitPool.contains(buddyID), !splitPool.isEmpty {
                balance -= exp.amount / Double(splitPool.count)
            }
        }
        return balance
    }

    /// Splitwise-style greedy minimum-transfer settlement solver
    func calculateSettlements() -> [ExpenseSettlementTransfer] {
        guard buddies.count >= 2, !expenses.isEmpty else { return [] }
        let buddyMap = Dictionary(uniqueKeysWithValues: buddies.map { ($0.id, $0) })

        var debtors: [(id: UUID, amount: Double)] = []
        var creditors: [(id: UUID, amount: Double)] = []

        for buddy in buddies {
            let net = netBalance(for: buddy.id)
            if net < -0.01 {
                debtors.append((buddy.id, -net))
            } else if net > 0.01 {
                creditors.append((buddy.id, net))
            }
        }

        debtors.sort { $0.amount > $1.amount }
        creditors.sort { $0.amount > $1.amount }

        var transfers: [ExpenseSettlementTransfer] = []
        var dIdx = 0
        var cIdx = 0

        while dIdx < debtors.count && cIdx < creditors.count {
            let payAmount = min(debtors[dIdx].amount, creditors[cIdx].amount)
            if payAmount >= 0.01,
               let from = buddyMap[debtors[dIdx].id],
               let to = buddyMap[creditors[cIdx].id] {
                transfers.append(ExpenseSettlementTransfer(fromBuddy: from, toBuddy: to, amount: payAmount))
            }
            debtors[dIdx].amount -= payAmount
            creditors[cIdx].amount -= payAmount

            if debtors[dIdx].amount < 0.01 { dIdx += 1 }
            if creditors[cIdx].amount < 0.01 { cIdx += 1 }
        }
        return transfers
    }
}

enum AIProvider: String, CaseIterable, Codable, Identifiable {
    case appleIntelligence = "Apple Intelligence (Built-in AI)"
    case openRouter = "OpenRouter (HK Free Cloud AI)"
    case gemini = "Google Gemini"
    case openAI = "OpenAI Compatible"

    var id: String { rawValue }

    var defaultModel: String {
        switch self {
        case .appleIntelligence: return "apple-foundation-on-device"
        case .openRouter: return "google/gemma-4-31b-it:free"
        case .gemini: return "gemini-3.5-flash-lite"
        case .openAI: return "gpt-4o-mini"
        }
    }

    var defaultBaseURL: String {
        switch self {
        case .openRouter: return "https://openrouter.ai/api/v1"
        default: return "https://api.openai.com/v1"
        }
    }
}

struct GoogleUserProfile: Codable, Hashable, Identifiable {
    var id: String          // Google 'sub' unique subject ID
    var name: String
    var email: String
    var pictureURL: String?
    var accessToken: String
    var refreshToken: String?
    var signedInAt: Date

    var initials: String {
        let parts = name.split(separator: " ")
        if parts.count >= 2 {
            return "\(parts[0].prefix(1))\(parts[1].prefix(1))".uppercased()
        }
        return String(name.prefix(2)).uppercased()
    }
}

struct UserPreferences: Codable {
    var favoriteCategories: [PlaceCategory] = [.food, .hiddenGem, .photoSpot]
    var pace: TravelPace = .balanced
    var preferredBudget: BudgetLevel = .moderate
    var aiProvider: AIProvider = .appleIntelligence
    var aiModelName: String = "apple-foundation-on-device"
    var openAIBaseURL: String = "https://openrouter.ai/api/v1"
}
