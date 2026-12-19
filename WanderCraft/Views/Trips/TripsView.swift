import SwiftUI

struct TripsView: View {
    @Environment(TravelStore.self) private var store
    @State private var showNewTripSheet = false
    @State private var showJoinTripSheet = false
    @State private var navigationPath: [UUID] = []

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ZStack {
                WCTheme.canvas.ignoresSafeArea()

                if store.trips.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "suitcase.rolling.fill")
                            .font(.system(size: 52))
                            .foregroundStyle(WCTheme.obsidian)
                        Text("No Trips Planned Yet")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(WCTheme.obsidian)
                        Text("Create a trip and customize your day-by-day itinerary with high-match places.")
                            .font(.subheadline)
                            .foregroundStyle(WCTheme.secondaryInk)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 36)
                        HStack(spacing: 10) {
                            Button {
                                showJoinTripSheet = true
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "person.2.badge.plus.fill")
                                        .font(.system(size: 13, weight: .bold))
                                    Text("Join Trip")
                                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                                }
                                .padding(.horizontal, 18)
                                .frame(height: 50)
                                .background(Color.white, in: Capsule())
                                .foregroundStyle(WCTheme.obsidian)
                                .shadow(color: .black.opacity(0.06), radius: 8, y: 3)
                            }

                            Button {
                                showNewTripSheet = true
                            } label: {
                                HStack(spacing: 8) {
                                    Text("Create New Trip")
                                        .font(.system(size: 15, weight: .bold, design: .rounded))
                                    Image(systemName: "plus")
                                        .font(.system(size: 13, weight: .black))
                                }
                                .padding(.horizontal, 22)
                                .frame(height: 50)
                                .background(WCTheme.obsidian, in: Capsule())
                                .foregroundStyle(.white)
                            }
                        }
                    }
                } else {
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 18) {
                            // Editorial Header
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("MY TRIPS")
                                        .font(.system(size: 26, weight: .black, design: .rounded))
                                        .tracking(-0.5)
                                        .foregroundStyle(WCTheme.obsidian)
                                    Text("Tap a trip to view & customize its timeline")
                                        .font(.caption)
                                        .foregroundStyle(WCTheme.secondaryInk)
                                }
                                Spacer()
                                HStack(spacing: 8) {
                                    Button {
                                        showJoinTripSheet = true
                                    } label: {
                                        HStack(spacing: 5) {
                                            Image(systemName: "person.2.fill")
                                                .font(.system(size: 11.5, weight: .bold))
                                            Text("Join")
                                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                        }
                                        .padding(.horizontal, 13)
                                        .frame(height: 38)
                                        .background(Color.white, in: Capsule())
                                        .foregroundStyle(WCTheme.obsidian)
                                        .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        showNewTripSheet = true
                                    } label: {
                                        HStack(spacing: 6) {
                                            Image(systemName: "plus")
                                                .font(.system(size: 12, weight: .black))
                                            Text("New Trip")
                                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                        }
                                        .padding(.horizontal, 15)
                                        .frame(height: 38)
                                        .background(WCTheme.obsidian, in: Capsule())
                                        .foregroundStyle(.white)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.top, 10)

                            ForEach(store.trips) { trip in
                                NavigationLink(value: trip.id) {
                                    EditorialTripSummaryCard(
                                        trip: trip,
                                        onDelete: { store.deleteTrip(trip) }
                                    )
                                }
                                .buttonStyle(.plain)
                                .padding(.horizontal, 16)
                            }
                        }
                        .padding(.bottom, 100)
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: UUID.self) { tripID in
                TripDetailView(tripID: tripID)
            }
            .sheet(isPresented: $showNewTripSheet) {
                NewTripSheet()
            }
            .sheet(isPresented: $showJoinTripSheet) {
                JoinSharedTripSheet()
            }
            .onAppear {
                consumePendingOpenedTrip()
            }
            .onChange(of: store.pendingOpenedTripID) { _, _ in
                consumePendingOpenedTrip()
            }
        }
    }

    private func consumePendingOpenedTrip() {
        if let targetID = store.pendingOpenedTripID {
            store.pendingOpenedTripID = nil
            if !navigationPath.contains(targetID) {
                navigationPath.append(targetID)
            }
        }
    }
}

struct EditorialTripSummaryCard: View {
    let trip: Trip
    let onDelete: () -> Void

    private var heroPhotoURL: String {
        trip.stops.first?.place.resolvedPhotoURL
            ?? PlaceCategory.photoSpot.fallbackPhotoURL
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ZStack(alignment: .bottomLeading) {
                TravelPhotoView(urlString: heroPhotoURL, category: .photoSpot, title: trip.destinationCity)
                    .frame(height: 175)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                LinearGradient(
                    colors: [.clear, .black.opacity(0.68)],
                    startPoint: .center,
                    endPoint: .bottom
                )
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(trip.destinationCity.uppercased())
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .tracking(0.8)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(WCTheme.mintSticker, in: Capsule())
                            .foregroundStyle(WCTheme.obsidian)

                        Text(trip.title)
                            .font(.system(size: 21, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    }
                    Spacer()
                    Text("\(trip.totalDays) Days")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.92), in: Capsule())
                        .foregroundStyle(WCTheme.obsidian)
                }
                .padding(14)
            }

            HStack(spacing: 12) {
                Label(
                    trip.startDate.formatted(date: .abbreviated, time: .omitted),
                    systemImage: "calendar"
                )
                Label("\(trip.stops.count) Places", systemImage: "map")

                if !trip.buddies.isEmpty {
                    OverlappingBuddyStack(buddies: trip.buddies, size: 22, maxVisible: 3)
                }

                Spacer()

                if trip.buddies.count > 1 {
                    let perPersonVal = trip.totalLoggedExpenses > 0 ? trip.perPersonLoggedExpense : trip.perPersonEstimatedBudget
                    Text("\(trip.totalLoggedExpenses > 0 ? "" : "~")\(trip.currencySymbol)\(Int(round(perPersonVal)))/ea")
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                        .foregroundStyle(WCTheme.obsidian)
                } else {
                    Text("~\(trip.currencySymbol)\(Int(trip.totalEstimatedBudget))")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundStyle(WCTheme.obsidian)
                }

                Menu {
                    Button(role: .destructive, action: onDelete) {
                        Label("Delete Trip", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(WCTheme.secondaryInk)
                        .frame(width: 30, height: 30)
                        .background(WCTheme.subtlePill, in: Circle())
                }
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(WCTheme.secondaryInk)
            .padding(.horizontal, 4)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.06), radius: 18, y: 8)
        )
    }
}

struct NewTripSheet: View {
    @Environment(TravelStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var title: String = ""
    @State private var destinationCity: String = "Da Nang"
    @State private var startDate: Date = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
    @State private var totalDays: Int = 3
    @State private var notes: String = ""
    @State private var autoPopulateCurated: Bool = true

    private let popularQuickCities = ["Da Nang", "Tokyo", "Kyoto", "Seoul", "Hong Kong", "London", "Paris"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Destination") {
                    TextField("City (e.g. Tokyo, Kyoto, Osaka, Rome)", text: $destinationCity)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(popularQuickCities, id: \.self) { city in
                                Button(city) {
                                    destinationCity = city
                                }
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    destinationCity == city ? WCTheme.obsidian : WCTheme.subtlePill,
                                    in: Capsule()
                                )
                                .foregroundStyle(destinationCity == city ? .white : WCTheme.obsidian)
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    TextField("Trip Title (optional)", text: $title)
                }

                Section("Dates & Duration") {
                    DatePicker("Start Date", selection: $startDate, displayedComponents: .date)
                    Stepper("Duration: \(totalDays) Days", value: $totalDays, in: 1...14)
                }

                Section("Smart Start") {
                    Toggle("Auto-fill Top Recommended Spots", isOn: $autoPopulateCurated)
                    Text("Pre-populates high-match curated spots matching your Traveler DNA so you can customize immediately.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Trip Notes") {
                    TextField("Vibe or reminders", text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle("New Custom Trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        store.createTrip(
                            title: title,
                            destinationCity: destinationCity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Tokyo" : destinationCity,
                            startDate: startDate,
                            totalDays: totalDays,
                            notes: notes,
                            autoPopulateCurated: autoPopulateCurated
                        )
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
        }
    }
}
