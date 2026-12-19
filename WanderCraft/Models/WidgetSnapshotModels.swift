import Foundation
import Security
import UIKit
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Lightweight codable stop item shared between WanderCraft and the iPhone Next-Stop Widget
struct WidgetStopItem: Codable, Hashable, Identifiable {
    var id: String
    var orderNumber: Int
    var dayNumber: Int
    var dateLabel: String
    var name: String
    var categoryName: String
    var categoryIcon: String
    var neighborhood: String
    var startTime: String
    var endTime: String?
    var stayDurationLabel: String
    var travelMinutesToNext: Int?
    var insiderTip: String
    var isCompleted: Bool
    /// Minutes from midnight (0...1439) for smart automatic time-of-day widget progression
    var endMinutesFromMidnight: Int?

    var timeWindowLabel: String {
        if let endTime, !endTime.isEmpty {
            return "\(startTime) – \(endTime)"
        }
        return startTime
    }
}

/// Complete lightweight snapshot of the active trip for Home Screen & Lock Screen Widgets
struct WidgetTripSnapshot: Codable, Hashable {
    var tripID: String
    var tripTitle: String
    var destinationCity: String
    var totalDays: Int
    var activeDay: Int
    var updatedAt: Date
    var upcomingStops: [WidgetStopItem]

    static let sample = WidgetTripSnapshot(
        tripID: "sample",
        tripTitle: "Da Nang 3-Day Eat & Play",
        destinationCity: "Da Nang",
        totalDays: 3,
        activeDay: 1,
        updatedAt: Date(),
        upcomingStops: [
            WidgetStopItem(
                id: "1",
                orderNumber: 1,
                dayNumber: 1,
                dateLabel: "Day 1",
                name: "Bánh Xèo Bà Dưỡng",
                categoryName: "Food & Dining",
                categoryIcon: "fork.knife",
                neighborhood: "Hải Châu",
                startTime: "11:30 AM",
                endTime: "12:45 PM",
                stayDurationLabel: "1h 15m",
                travelMinutesToNext: 14,
                insiderTip: "Order crispy sizzling pancakes with peanut-liver sauce.",
                isCompleted: false,
                endMinutesFromMidnight: 12 * 60 + 45
            ),
            WidgetStopItem(
                id: "2",
                orderNumber: 2,
                dayNumber: 1,
                dateLabel: "Day 1",
                name: "Marble Mountains",
                categoryName: "Culture & History",
                categoryIcon: "building.columns.fill",
                neighborhood: "Ngũ Hành Sơn",
                startTime: "01:00 PM",
                endTime: "02:45 PM",
                stayDurationLabel: "1h 45m",
                travelMinutesToNext: 12,
                insiderTip: "Take the glass elevator up Thủy Sơn to save energy.",
                isCompleted: false,
                endMinutesFromMidnight: 14 * 60 + 45
            ),
            WidgetStopItem(
                id: "3",
                orderNumber: 3,
                dayNumber: 1,
                dateLabel: "Day 1",
                name: "My Khe Beach Sunset",
                categoryName: "Nature & Views",
                categoryIcon: "leaf.fill",
                neighborhood: "Sơn Trà",
                startTime: "04:30 PM",
                endTime: "06:00 PM",
                stayDurationLabel: "1h 30m",
                travelMinutesToNext: nil,
                insiderTip: "Golden hour along Vo Nguyen Giap beachfront.",
                isCompleted: false,
                endMinutesFromMidnight: 18 * 60
            )
        ]
    )
}

enum WidgetBridgeStore {
    private static let keychainService = "com.tszwaihui.wandercraft.travel.widgetbridge"
    private static let keychainAccount = "activeTripSnapshot.v1"
    private static let defaultsKey = "wandercraft.widget.activeSnapshot.v1"
    private static let firestoreProjectID = "wandercraft-518207"

    /// Simulator shared temp fallback path (works when simulator builds run unsigned with CODE_SIGNING_ALLOWED=NO)
    private static var simulatorSharedFileURL: URL? {
        #if targetEnvironment(simulator)
        return URL(fileURLWithPath: "/tmp/wandercraft_sim_widget_snapshot.json")
        #else
        return nil
        #endif
    }

    // MARK: - Keychain Read/Write (Works 100% Offline on Free Personal Team via `GHFPUM54QB.*`!)

    private static func saveToSharedKeychain(_ data: Data) {
        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount
        ]
        SecItemDelete(baseQuery as CFDictionary)

        var addQuery = baseQuery
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(addQuery as CFDictionary, nil)
    }

    private static func readFromSharedKeychain() -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: keychainAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        return data
    }

    /// Publishes latest active trip & next-stop snapshot from main app -> iPhone Home & Lock Screen Widgets
    static func publishSnapshot(_ snapshot: WidgetTripSnapshot) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(snapshot) else { return }

        // 1. Shared Keychain (`$(AppIdentifierPrefix)com.tszwaihui.wandercraft.travel`) — instant 0ms offline on real iPhones!
        saveToSharedKeychain(data)

        // 2. Local defaults & simulator shared file
        UserDefaults.standard.set(data, forKey: defaultsKey)
        if let simURL = simulatorSharedFileURL {
            try? data.write(to: simURL, options: .atomic)
        }

        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    /// Synchronous instant lookup for WidgetKit `getSnapshot` & `getTimeline`
    static func loadSnapshot() -> WidgetTripSnapshot? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        if let kcData = readFromSharedKeychain(),
           let snap = try? decoder.decode(WidgetTripSnapshot.self, from: kcData) {
            return snap
        }

        if let simURL = simulatorSharedFileURL,
           let simData = try? Data(contentsOf: simURL),
           let snap = try? decoder.decode(WidgetTripSnapshot.self, from: simData) {
            return snap
        }

        if let localData = UserDefaults.standard.data(forKey: defaultsKey),
           let snap = try? decoder.decode(WidgetTripSnapshot.self, from: localData) {
            return snap
        }

        return nil
    }

    /// Parses `"11:30 AM"` / `"02:45 PM"` into minutes from midnight (`0...1439`)
    static func parseMinutesFromMidnight(_ timeString: String?) -> Int? {
        guard let raw = timeString?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        for fmt in ["hh:mm a", "h:mm a", "HH:mm"] {
            formatter.dateFormat = fmt
            if let d = formatter.date(from: raw) {
                let comps = Calendar.current.dateComponents([.hour, .minute], from: d)
                return (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
            }
        }
        return nil
    }
}
