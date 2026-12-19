import Foundation
import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins

enum TripJoinError: LocalizedError {
    case emptyInput
    case invalidCodeOrLink
    case tripNotFoundOnCloud(String)

    var errorDescription: String? {
        switch self {
        case .emptyInput:
            return "Please enter an Invite Code (e.g. WC-8K4P9M) or paste an Invite Link."
        case .invalidCodeOrLink:
            return "Could not recognize that Invite Code or Link. Ask your friend to tap 'Share Invite Link' again."
        case .tripNotFoundOnCloud(let code):
            return "Invite Code '\(code)' was not found on live cloud yet. Tip: Ask your friend to send the full 'Share Invite Link' via WhatsApp/AirDrop so you can join immediately!"
        }
    }
}

struct CloudTripSnapshot {
    let trip: Trip
    let revision: Int
    let updatedBy: String
}

final class TripCloudSyncService: @unchecked Sendable {
    static let shared = TripCloudSyncService()

    /// Official WanderCraft Google Cloud / Firestore project ID ($0 Spark Plan)
    private let projectID = "wandercraft-518207"

    // MARK: - Invite Code Generation & Normalization

    func generateInviteCode() -> String {
        let alphabet = Array("23456789ABCDEFGHJKLMNPQRSTUVWXYZ")
        var suffix = ""
        for _ in 0..<6 {
            if let ch = alphabet.randomElement() {
                suffix.append(ch)
            }
        }
        return "WC-\(suffix)"
    }

    func normalizeDocID(from rawCode: String) -> String {
        let upper = rawCode
            .uppercased()
            .filter { $0.isLetter || $0.isNumber }
        if upper.count == 6 && !upper.hasPrefix("WC") {
            return "WC\(upper)"
        }
        return upper
    }

    func displayInviteCode(from rawCode: String) -> String {
        let norm = normalizeDocID(from: rawCode)
        if norm.hasPrefix("WC"), norm.count > 2 {
            let rest = norm.dropFirst(2)
            return "WC-\(rest)"
        }
        return rawCode.uppercased()
    }

    // MARK: - Tier 1: Real-Time Cloud Firestore Co-Editing REST API ($0 Free, Zero SDKs)

    private func firestoreDocURL(for rawCode: String) -> URL? {
        let docID = normalizeDocID(from: rawCode)
        guard docID.count >= 6 else { return nil }
        return URL(string: "https://firestore.googleapis.com/v1/projects/\(projectID)/databases/(default)/documents/sharedTrips/\(docID)")
    }

    func pushSharedTrip(_ trip: Trip, updatedBy: String) async -> Bool {
        guard let code = trip.inviteCode,
              let url = firestoreDocURL(for: code) else { return false }

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let tripData = try? encoder.encode(trip),
              let tripJSONString = String(data: tripData, encoding: .utf8) else {
            return false
        }

        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        let payload: [String: Any] = [
            "fields": [
                "tripJSON": ["stringValue": tripJSONString],
                "revision": ["integerValue": "\(trip.syncRevision)"],
                "updatedBy": ["stringValue": updatedBy],
                "updatedAt": ["integerValue": "\(nowMs)"]
            ]
        ]

        guard let bodyData = try? JSONSerialization.data(withJSONObject: payload) else {
            return false
        }

        var req = URLRequest(url: url)
        req.httpMethod = "PATCH"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.timeoutInterval = 12
        req.httpBody = bodyData

        do {
            let (_, resp) = try await URLSession.shared.data(for: req)
            if let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) {
                return true
            }
        } catch {
            // Gracefully stay offline-first if network or Firestore is unavailable
        }
        return false
    }

    func pullSharedTrip(inviteCode: String) async -> CloudTripSnapshot? {
        guard let url = firestoreDocURL(for: inviteCode) else { return nil }

        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.timeoutInterval = 10

        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode),
                  let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let fields = root["fields"] as? [String: Any],
                  let tripJSONField = fields["tripJSON"] as? [String: Any],
                  let tripJSONString = tripJSONField["stringValue"] as? String,
                  let tripData = tripJSONString.data(using: .utf8) else {
                return nil
            }

            let revString = (fields["revision"] as? [String: Any])?["integerValue"] as? String ?? "0"
            let revision = Int(revString) ?? 0
            let updatedBy = (fields["updatedBy"] as? [String: Any])?["stringValue"] as? String ?? "Friend"

            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            if let decoded = try? decoder.decode(Trip.self, from: tripData) {
                return CloudTripSnapshot(trip: decoded, revision: revision, updatedBy: updatedBy)
            }
            if let fallbackDecoded = try? JSONDecoder().decode(Trip.self, from: tripData) {
                return CloudTripSnapshot(trip: fallbackDecoded, revision: revision, updatedBy: updatedBy)
            }
        } catch {
            return nil
        }
        return nil
    }

    // MARK: - Tier 2: Portable Compressed `wandercraft://join` Link (Works 100% Offline & Instant via WhatsApp/AirDrop!)

    func makePortableInviteURL(for trip: Trip) -> URL? {
        let code = trip.inviteCode ?? generateInviteCode()
        var comps = URLComponents()
        comps.scheme = "wandercraft"
        comps.host = "join"

        var items = [URLQueryItem(name: "code", value: displayInviteCode(from: code))]
        if let pkg = compressTripPayload(trip) {
            items.append(URLQueryItem(name: "pkg", value: pkg))
        }
        comps.queryItems = items
        return comps.url
    }

    func makeCompactQRJoinString(for trip: Trip) -> String {
        // 1. If full compressed trip fits comfortably in a QR code, use it directly
        if let fullURL = makePortableInviteURL(for: trip),
           fullURL.absoluteString.count <= 1750 {
            return fullURL.absoluteString
        }

        // 2. Otherwise strip verbose descriptions/tips/URLs into a slim trip clone so QR still embeds 100% of stops, buddies & expenses!
        var slimTrip = trip
        slimTrip.notes = String(trip.notes.prefix(80))
        slimTrip.stops = trip.stops.map { stop in
            var s = stop
            s.customNotes = ""
            s.place.summary = ""
            s.place.insiderTip = ""
            s.place.imageURL = nil
            s.place.tags = []
            return s
        }
        if let slimURL = makePortableInviteURL(for: slimTrip),
           slimURL.absoluteString.count <= 1950 {
            return slimURL.absoluteString
        }

        // 3. Ultra-large trips fall back to live Hong Kong Cloud Firestore code
        let code = displayInviteCode(from: trip.inviteCode ?? "")
        return "wandercraft://join?code=\(code)"
    }

    func makeShareInviteMessage(for trip: Trip, inviterName: String) -> String {
        let code = displayInviteCode(from: trip.inviteCode ?? "")
        let link = makePortableInviteURL(for: trip)?.absoluteString ?? "wandercraft://join?code=\(code)"
        return """
        ✈️ Join my \(trip.destinationCity) trip "\(trip.title)" (\(trip.totalDays) days) on WanderCraft!
        🔑 Invite Code: \(code)
        👉 Tap to open & co-edit in WanderCraft:
        \(link)
        """
    }

    func parseJoinInput(_ rawInput: String) -> (inviteCode: String?, embeddedTrip: Trip?) {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return (nil, nil) }

        // 1. Check if input contains a `wandercraft://join?...` URL anywhere inside pasted message text
        if let range = trimmed.range(of: "wandercraft://join\\S+", options: .regularExpression) {
            let urlStr = String(trimmed[range])
            if let url = URL(string: urlStr),
               let comps = URLComponents(url: url, resolvingAgainstBaseURL: false) {
                let code = comps.queryItems?.first(where: { $0.name == "code" })?.value
                var embedded: Trip? = nil
                if let pkg = comps.queryItems?.first(where: { $0.name == "pkg" })?.value {
                    embedded = decompressTripPayload(pkg)
                }
                let finalCode = code.map(displayInviteCode(from:)) ?? embedded?.inviteCode
                return (finalCode, embedded)
            }
        }

        // 2. Check if user pasted a raw `WC-XXXXXX` or 6-8 alphanumeric code
        let cleaned = normalizeDocID(from: trimmed)
        if cleaned.count >= 6 && cleaned.count <= 14 {
            return (displayInviteCode(from: cleaned), nil)
        }

        return (nil, nil)
    }

    // MARK: - Native zlib Compression + Base64URL

    private func compressTripPayload(_ trip: Trip) -> String? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let jsonData = try? encoder.encode(trip),
              let compressed = try? (jsonData as NSData).compressed(using: .zlib) as Data else {
            return nil
        }
        return compressed.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private func decompressTripPayload(_ pkg: String) -> Trip? {
        var base64 = pkg
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let rem = base64.count % 4
        if rem > 0 {
            base64.append(String(repeating: "=", count: 4 - rem))
        }
        guard let compressed = Data(base64Encoded: base64),
              let decompressed = try? (compressed as NSData).decompressed(using: .zlib) as Data else {
            return nil
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let trip = try? decoder.decode(Trip.self, from: decompressed) {
            return trip
        }
        return try? JSONDecoder().decode(Trip.self, from: decompressed)
    }

    // MARK: - Crisp Native QR Code Generator

    func generateQRCodeImage(from content: String) -> UIImage? {
        let context = CIContext()
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(content.utf8)
        filter.correctionLevel = "M"

        guard let outputImage = filter.outputImage else { return nil }
        let scaled = outputImage.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        guard let cgImage = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
