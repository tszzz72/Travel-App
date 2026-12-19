import WidgetKit
import SwiftUI

struct NextStopTimelineEntry: TimelineEntry {
    let date: Date
    let tripTitle: String
    let destinationCity: String
    let tripID: String
    let totalDays: Int
    let currentStop: WidgetStopItem?
    let followingStops: [WidgetStopItem]
    let isSamplePlaceholder: Bool

    var deepLinkURL: URL? {
        guard !isSamplePlaceholder, !tripID.isEmpty, tripID != "sample" else {
            return URL(string: "wandercraft://widget")
        }
        var comps = URLComponents()
        comps.scheme = "wandercraft"
        comps.host = "widget"
        var items = [URLQueryItem(name: "tripID", value: tripID)]
        if let stop = currentStop {
            items.append(URLQueryItem(name: "day", value: "\(stop.dayNumber)"))
            items.append(URLQueryItem(name: "stopID", value: stop.id))
        }
        comps.queryItems = items
        return comps.url
    }
}

struct WanderCraftNextStopProvider: TimelineProvider {
    func placeholder(in context: Context) -> NextStopTimelineEntry {
        makeEntry(from: .sample, at: Date(), activeSlice: WidgetTripSnapshot.sample.upcomingStops, isPlaceholder: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (NextStopTimelineEntry) -> Void) {
        if let snap = WidgetBridgeStore.loadSnapshot() {
            let remaining = snap.upcomingStops.filter { !$0.isCompleted }
            completion(makeEntry(from: snap, at: Date(), activeSlice: remaining, isPlaceholder: false))
        } else {
            completion(makeEntry(from: .sample, at: Date(), activeSlice: WidgetTripSnapshot.sample.upcomingStops, isPlaceholder: context.isPreview))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NextStopTimelineEntry>) -> Void) {
        let now = Date()
        guard let snap = WidgetBridgeStore.loadSnapshot() else {
            let fallback = makeEntry(from: .sample, at: now, activeSlice: WidgetTripSnapshot.sample.upcomingStops, isPlaceholder: true)
            let refresh = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
            completion(Timeline(entries: [fallback], policy: .after(refresh)))
            return
        }

        let uncompleted = snap.upcomingStops.filter { !$0.isCompleted }
        guard !uncompleted.isEmpty else {
            let doneEntry = makeEntry(from: snap, at: now, activeSlice: [], isPlaceholder: false)
            let refresh = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
            completion(Timeline(entries: [doneEntry], policy: .after(refresh)))
            return
        }

        // Build smart time-aware progression entries throughout today so the widget auto-advances when each stop ends!
        let cal = Calendar.current
        let nowComps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: now)
        let nowMins = (nowComps.hour ?? 0) * 60 + (nowComps.minute ?? 0)

        let activeDay = uncompleted.first?.dayNumber ?? snap.activeDay
        // Filter out stops on the current active day whose scheduled endTime has already passed today (unless all have passed)
        let timeFiltered: [WidgetStopItem] = {
            let futureTodayOrLater = uncompleted.filter { item in
                if item.dayNumber > activeDay { return true }
                if let endM = item.endMinutesFromMidnight {
                    return endM > nowMins
                }
                return true
            }
            return futureTodayOrLater.isEmpty ? uncompleted : futureTodayOrLater
        }()

        var entries: [NextStopTimelineEntry] = [
            makeEntry(from: snap, at: now, activeSlice: timeFiltered, isPlaceholder: false)
        ]

        // Schedule future automatic transitions at each stop's `endMinutesFromMidnight` today
        for idx in 0..<min(4, timeFiltered.count) {
            let stop = timeFiltered[idx]
            guard stop.dayNumber == activeDay,
                  let endMins = stop.endMinutesFromMidnight,
                  endMins > nowMins else { continue }

            var fireComps = cal.dateComponents([.year, .month, .day], from: now)
            fireComps.hour = endMins / 60
            fireComps.minute = endMins % 60
            if let fireDate = cal.date(from: fireComps), fireDate > now {
                let remainingAfter = Array(timeFiltered.dropFirst(idx + 1))
                entries.append(
                    makeEntry(from: snap, at: fireDate, activeSlice: remainingAfter, isPlaceholder: false)
                )
            }
        }

        let nextReload = cal.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
        completion(Timeline(entries: entries, policy: .after(nextReload)))
    }

    private func makeEntry(
        from snap: WidgetTripSnapshot,
        at date: Date,
        activeSlice: [WidgetStopItem],
        isPlaceholder: Bool
    ) -> NextStopTimelineEntry {
        let head = activeSlice.first
        let tail = Array(activeSlice.dropFirst().prefix(3))
        return NextStopTimelineEntry(
            date: date,
            tripTitle: snap.tripTitle,
            destinationCity: snap.destinationCity,
            tripID: snap.tripID,
            totalDays: snap.totalDays,
            currentStop: head,
            followingStops: tail,
            isSamplePlaceholder: isPlaceholder
        )
    }
}

// MARK: - Editorial Widget Color Palette

private enum WidgetPalette {
    static let canvas = Color(red: 0.965, green: 0.965, blue: 0.957)
    static let card = Color.white
    static let subtlePill = Color(red: 0.925, green: 0.932, blue: 0.948)
    static let obsidian = Color(red: 0.082, green: 0.094, blue: 0.125)
    static let secondaryInk = Color(red: 0.40, green: 0.42, blue: 0.48)
    static let skyBlue = Color(red: 0.11, green: 0.66, blue: 1.0)
    static let mint = Color(red: 0.31, green: 0.91, blue: 0.59)
}

// MARK: - Root Adaptive Widget View

struct WanderCraftNextStopWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: NextStopTimelineEntry

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallHomeWidget
            case .systemMedium:
                mediumHomeWidget
            case .systemLarge:
                largeHomeWidget
            case .accessoryRectangular:
                lockScreenRectangular
            case .accessoryInline:
                lockScreenInline
            default:
                mediumHomeWidget
            }
        }
        .widgetURL(entry.deepLinkURL)
    }

    // MARK: - 1. Small Home Screen Widget (`.systemSmall`)

    private var smallHomeWidget: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                if let stop = entry.currentStop {
                    ZStack {
                        Circle()
                            .fill(WidgetPalette.skyBlue)
                            .frame(width: 20, height: 20)
                        Text("\(stop.orderNumber)")
                            .font(.system(size: 10.5, weight: .black, design: .rounded))
                            .foregroundStyle(.white)
                    }

                    Text("NEXT")
                        .font(.system(size: 9.5, weight: .black, design: .rounded))
                        .tracking(0.5)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2.5)
                        .background(WidgetPalette.mint, in: Capsule())
                        .foregroundStyle(WidgetPalette.obsidian)

                    Spacer(minLength: 0)

                    Text("D\(stop.dayNumber)")
                        .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(WidgetPalette.secondaryInk)
                } else {
                    Text(entry.destinationCity.uppercased())
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(WidgetPalette.mint, in: Capsule())
                        .foregroundStyle(WidgetPalette.obsidian)
                }
            }

            if let stop = entry.currentStop {
                Text(stop.startTime)
                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(WidgetPalette.skyBlue)
                    .padding(.top, 2)

                Text(stop.name)
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundStyle(WidgetPalette.obsidian)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)

                Spacer(minLength: 0)

                HStack(spacing: 4) {
                    Image(systemName: stop.categoryIcon)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(WidgetPalette.secondaryInk)
                    Text(stop.neighborhood.isEmpty ? entry.destinationCity : stop.neighborhood)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(WidgetPalette.secondaryInk)
                        .lineLimit(1)
                }

                HStack(spacing: 5) {
                    Label(stop.stayDurationLabel, systemImage: "hourglass")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(WidgetPalette.obsidian)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(WidgetPalette.subtlePill, in: Capsule())

                    if let transit = stop.travelMinutesToNext {
                        Text("→ \(transit)m")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(WidgetPalette.skyBlue)
                    }
                }
            } else {
                Spacer()
                Image(systemName: "checkmark.seal.fill")
                    .font(.title2)
                    .foregroundStyle(.green)
                Text("Trip Complete!")
                    .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(WidgetPalette.obsidian)
                Text(entry.tripTitle)
                    .font(.system(size: 11))
                    .foregroundStyle(WidgetPalette.secondaryInk)
                    .lineLimit(1)
                Spacer()
            }
        }
        .containerBackground(for: .widget) {
            WidgetPalette.canvas
        }
    }

    // MARK: - 2. Medium Home Screen Widget (`.systemMedium` — Next Stop + Up After!)

    private var mediumHomeWidget: some View {
        HStack(spacing: 12) {
            // Left Primary Column: Immediate Next Stop
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(entry.destinationCity.uppercased())
                        .font(.system(size: 9.5, weight: .black, design: .rounded))
                        .tracking(0.5)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(WidgetPalette.mint, in: Capsule())
                        .foregroundStyle(WidgetPalette.obsidian)

                    if let stop = entry.currentStop {
                        Text("DAY \(stop.dayNumber)")
                            .font(.system(size: 10, weight: .heavy, design: .rounded))
                            .foregroundStyle(WidgetPalette.secondaryInk)
                    }
                }

                if let stop = entry.currentStop {
                    Text(stop.timeWindowLabel)
                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(WidgetPalette.skyBlue)
                        .lineLimit(1)
                        .padding(.top, 1)

                    HStack(alignment: .top, spacing: 6) {
                        ZStack {
                            Circle()
                                .fill(WidgetPalette.skyBlue)
                                .frame(width: 21, height: 21)
                            Text("\(stop.orderNumber)")
                                .font(.system(size: 11, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                        }
                        .padding(.top, 1)

                        Text(stop.name)
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundStyle(WidgetPalette.obsidian)
                            .lineLimit(2)
                            .minimumScaleFactor(0.85)
                    }

                    Spacer(minLength: 0)

                    HStack(spacing: 6) {
                        Label(stop.neighborhood.isEmpty ? stop.categoryName : stop.neighborhood, systemImage: stop.categoryIcon)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(WidgetPalette.secondaryInk)
                            .lineLimit(1)

                        Spacer(minLength: 2)

                        Text("Stay \(stop.stayDurationLabel)")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(WidgetPalette.subtlePill, in: Capsule())
                            .foregroundStyle(WidgetPalette.obsidian)
                    }
                } else {
                    Spacer()
                    Text("All stops visited! 🎉")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundStyle(WidgetPalette.obsidian)
                    Text("Tap to open \(entry.tripTitle)")
                        .font(.system(size: 11.5))
                        .foregroundStyle(WidgetPalette.secondaryInk)
                    Spacer()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Right Column: "Up After" Queue
            if !entry.followingStops.isEmpty {
                VStack(alignment: .leading, spacing: 7) {
                    Text("UP AFTER")
                        .font(.system(size: 9.5, weight: .black, design: .rounded))
                        .tracking(0.6)
                        .foregroundStyle(WidgetPalette.secondaryInk)

                    ForEach(entry.followingStops.prefix(2)) { nextItem in
                        VStack(alignment: .leading, spacing: 1.5) {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(WidgetPalette.obsidian)
                                    .frame(width: 14, height: 14)
                                    .overlay(
                                        Text("\(nextItem.orderNumber)")
                                            .font(.system(size: 8.5, weight: .black, design: .rounded))
                                            .foregroundStyle(.white)
                                    )
                                Text(nextItem.startTime)
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundStyle(WidgetPalette.secondaryInk)
                            }
                            Text(nextItem.name)
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .foregroundStyle(WidgetPalette.obsidian)
                                .lineLimit(1)
                        }
                        .padding(7)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }

                    Spacer(minLength: 0)
                }
                .frame(width: 124)
            }
        }
        .containerBackground(for: .widget) {
            WidgetPalette.canvas
        }
    }

    // MARK: - 3. Large Home Screen Widget (`.systemLarge` — Full Day Timeline)

    private var largeHomeWidget: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Top Trip Banner
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(entry.destinationCity.uppercased())
                            .font(.system(size: 10, weight: .black, design: .rounded))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(WidgetPalette.mint, in: Capsule())
                            .foregroundStyle(WidgetPalette.obsidian)

                        if let stop = entry.currentStop {
                            Text("DAY \(stop.dayNumber) OF \(entry.totalDays)")
                                .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white.opacity(0.8))
                        }
                    }
                    Text(entry.tripTitle)
                        .font(.system(size: 15.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "airplane.circle.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(WidgetPalette.mint)
            }
            .padding(12)
            .background(WidgetPalette.obsidian, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            if let stop = entry.currentStop {
                // Hero Next Stop Card
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Label("NEXT STOP", systemImage: "location.north.line.fill")
                            .font(.system(size: 10, weight: .black, design: .rounded))
                            .foregroundStyle(WidgetPalette.skyBlue)
                        Spacer()
                        Text(stop.timeWindowLabel)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundStyle(WidgetPalette.skyBlue)
                    }

                    HStack(spacing: 8) {
                        ZStack {
                            Circle()
                                .fill(WidgetPalette.skyBlue)
                                .frame(width: 24, height: 24)
                            Text("\(stop.orderNumber)")
                                .font(.system(size: 12, weight: .black, design: .rounded))
                                .foregroundStyle(.white)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(stop.name)
                                .font(.system(size: 17, weight: .heavy, design: .rounded))
                                .foregroundStyle(WidgetPalette.obsidian)
                                .lineLimit(1)
                            Text("\(stop.categoryName) · \(stop.neighborhood) · Stay \(stop.stayDurationLabel)")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(WidgetPalette.secondaryInk)
                                .lineLimit(1)
                        }
                    }

                    if !stop.insiderTip.isEmpty {
                        Text("💡 \(stop.insiderTip)")
                            .font(.system(size: 11))
                            .foregroundStyle(WidgetPalette.secondaryInk)
                            .lineLimit(1)
                    }
                }
                .padding(12)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                // Upcoming Route Queue
                if !entry.followingStops.isEmpty {
                    Text("COMING UP NEXT")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .tracking(0.5)
                        .foregroundStyle(WidgetPalette.secondaryInk)
                        .padding(.top, 2)

                    ForEach(entry.followingStops.prefix(3)) { item in
                        HStack(spacing: 10) {
                            ZStack {
                                Circle()
                                    .fill(WidgetPalette.obsidian)
                                    .frame(width: 20, height: 20)
                                Text("\(item.orderNumber)")
                                    .font(.system(size: 10, weight: .black, design: .rounded))
                                    .foregroundStyle(.white)
                            }

                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.name)
                                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(WidgetPalette.obsidian)
                                    .lineLimit(1)
                                Text("\(item.timeWindowLabel) · \(item.neighborhood)")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(WidgetPalette.secondaryInk)
                                    .lineLimit(1)
                            }

                            Spacer()

                            Text(item.stayDurationLabel)
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(WidgetPalette.subtlePill, in: Capsule())
                                .foregroundStyle(WidgetPalette.obsidian)
                        }
                        .padding(.vertical, 2)
                    }
                }
                Spacer(minLength: 0)
            } else {
                Spacer()
                Text("All planned stops completed! Tap to add more places.")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(WidgetPalette.secondaryInk)
                Spacer()
            }
        }
        .containerBackground(for: .widget) {
            WidgetPalette.canvas
        }
    }

    // MARK: - 4. iPhone Lock Screen Rectangular Widget (`.accessoryRectangular`)

    private var lockScreenRectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let stop = entry.currentStop {
                HStack(spacing: 4) {
                    Image(systemName: "location.north.line.fill")
                        .font(.system(size: 10, weight: .bold))
                    Text("DAY \(stop.dayNumber) · \(stop.startTime)")
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                }
                .widgetAccentable()

                Text(stop.name)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .lineLimit(1)

                Text("\(stop.neighborhood.isEmpty ? entry.destinationCity : stop.neighborhood) · Stay \(stop.stayDurationLabel)")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            } else {
                Text(entry.destinationCity)
                    .font(.headline)
                Text("All stops completed!")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .containerBackground(for: .widget) {
            Color.clear
        }
    }

    // MARK: - 5. iPhone Lock Screen Inline Above-Clock Widget (`.accessoryInline`)

    private var lockScreenInline: some View {
        Group {
            if let stop = entry.currentStop {
                Label("\(stop.startTime) \(stop.name)", systemImage: "mappin.and.ellipse")
            } else {
                Label("\(entry.destinationCity) Trip Ready", systemImage: "airplane")
            }
        }
        .containerBackground(for: .widget) {
            Color.clear
        }
    }
}

struct WanderCraftNextStopWidget: Widget {
    let kind: String = "WanderCraftNextStopWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: WanderCraftNextStopProvider()) { entry in
            WanderCraftNextStopWidgetView(entry: entry)
        }
        .configurationDisplayName("Next Trip Stop")
        .description("See your next itinerary stop, arrival time, stay duration, and upcoming route right on your Home Screen or Lock Screen.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .systemLarge,
            .accessoryRectangular,
            .accessoryInline
        ])
    }
}

@main
struct WanderCraftWidgetBundle: WidgetBundle {
    var body: some Widget {
        WanderCraftNextStopWidget()
    }
}
