import SwiftUI

struct AddToItinerarySheet: View {
    @Environment(TravelStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let place: RecommendedPlace

    @State private var selectedTripID: UUID? = nil
    @State private var selectedDay: Int = 1
    @State private var startTime: String = "10:30 AM"
    @State private var notes: String = ""
    @State private var estimatedCost: Double = 20
    @State private var isMustVisit: Bool = true
    @State private var creatingNewTrip: Bool = false
    @State private var newTripTitle: String = ""
    @State private var newTripDays: Int = 3

    private let quickTimes = ["09:00 AM", "11:30 AM", "02:00 PM", "05:00 PM", "07:30 PM"]

    private var selectedTrip: Trip? {
        store.trips.first { $0.id == selectedTripID }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: place.category.icon)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(width: 42, height: 42)
                            .background(place.category.accentColor, in: RoundedRectangle(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(place.name)
                                .font(.headline)
                            Text("\(place.city) · \(place.category.rawValue)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section("Select Trip") {
                    if store.trips.isEmpty || creatingNewTrip {
                        TextField("New Trip Name (e.g. \(place.city) Getaway)", text: $newTripTitle)
                        Stepper("Duration: \(newTripDays) Days", value: $newTripDays, in: 1...14)
                        if !store.trips.isEmpty {
                            Button("Choose Existing Trip Instead") {
                                creatingNewTrip = false
                            }
                            .font(.caption)
                        }
                    } else {
                        Picker("Trip", selection: $selectedTripID) {
                            ForEach(store.trips) { trip in
                                Text("\(trip.title) (\(trip.totalDays)d)").tag(Optional(trip.id))
                            }
                        }
                        if let trip = selectedTrip {
                            Picker("Day", selection: $selectedDay) {
                                ForEach(1...trip.totalDays, id: \.self) { day in
                                    Text("Day \(day) (\(trip.stops(forDay: day).count) stops)").tag(day)
                                }
                            }
                        }
                        Button("+ Create a New Trip for \(place.city)") {
                            creatingNewTrip = true
                            newTripTitle = "\(place.city) Custom Trip"
                        }
                        .font(.caption.weight(.semibold))
                    }
                }

                Section("Schedule & Customization") {
                    TextField("Time Slot (e.g. 10:30 AM)", text: $startTime)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(quickTimes, id: \.self) { slot in
                                Button(slot) {
                                    startTime = slot
                                }
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(
                                    startTime == slot ? Color.indigo : Color.secondary.opacity(0.14),
                                    in: Capsule()
                                )
                                .foregroundStyle(startTime == slot ? .white : .primary)
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Toggle("Mark as Must-Visit Priority ★", isOn: $isMustVisit)

                    HStack {
                        Text("Estimated Budget (USD)")
                        Spacer()
                        TextField("Cost", value: $estimatedCost, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                    }

                    TextField("Personal note (default: Insider Tip)", text: $notes, axis: .vertical)
                        .lineLimit(2...4)
                }
            }
            .navigationTitle("Add to Itinerary")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                startTime = place.category.bestDefaultTimeSlot
                estimatedCost = store.estimatedCost(for: place.priceLevel)
                notes = place.insiderTip
                if let matchingCityTrip = store.trips.first(where: {
                    $0.destinationCity.caseInsensitiveCompare(place.city) == .orderedSame
                }) {
                    selectedTripID = matchingCityTrip.id
                } else {
                    selectedTripID = store.trips.first?.id
                }
                if store.trips.isEmpty {
                    creatingNewTrip = true
                    newTripTitle = "\(place.city) Explorer"
                }
            }
            .onChange(of: selectedTripID) { _, _ in
                if let trip = selectedTrip, selectedDay > trip.totalDays {
                    selectedDay = 1
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add Stop") {
                        saveToItinerary()
                    }
                    .fontWeight(.bold)
                }
            }
        }
    }

    private func saveToItinerary() {
        let targetTripID: UUID
        let targetDay: Int

        if store.trips.isEmpty || creatingNewTrip {
            let created = store.createTrip(
                title: newTripTitle.isEmpty ? "\(place.city) Trip" : newTripTitle,
                destinationCity: place.city,
                startDate: Date(),
                totalDays: newTripDays,
                notes: "Custom itinerary built with WanderCraft",
                autoPopulateCurated: false
            )
            targetTripID = created.id
            targetDay = 1
        } else if let id = selectedTripID {
            targetTripID = id
            targetDay = selectedDay
        } else {
            return
        }

        store.addPlaceToTrip(
            place: place,
            tripID: targetTripID,
            dayNumber: targetDay,
            startTime: startTime,
            notes: notes,
            estimatedCost: estimatedCost,
            isMustVisit: isMustVisit
        )
        dismiss()
    }
}
