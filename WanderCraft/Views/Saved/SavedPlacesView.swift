import SwiftUI

struct SavedPlacesView: View {
    @Environment(TravelStore.self) private var store
    @State private var selectedPlaceForDetail: RecommendedPlace? = nil
    @State private var selectedPlaceForQuickAdd: RecommendedPlace? = nil

    var body: some View {
        ZStack {
            WCTheme.canvas.ignoresSafeArea()

            if store.savedPlaces.isEmpty {
                VStack(spacing: 16) {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 46))
                        .foregroundStyle(.pink)
                        .frame(width: 84, height: 84)
                        .background(Color.white, in: Circle())
                        .shadow(color: .black.opacity(0.06), radius: 14, y: 5)

                    Text("Your Wishlist is Empty")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(WCTheme.obsidian)

                    Text("Tap the heart button on any spot card to save high-match places for upcoming trips.")
                        .font(.subheadline)
                        .foregroundStyle(WCTheme.secondaryInk)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 36)

                    Button {
                        store.selectedTab = 0
                    } label: {
                        Text("Discover Places")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .padding(.horizontal, 24)
                            .frame(height: 48)
                            .background(WCTheme.obsidian, in: Capsule())
                            .foregroundStyle(.white)
                    }
                }
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("SAVED SPOTS")
                                .font(.system(size: 26, weight: .black, design: .rounded))
                                .tracking(-0.5)
                                .foregroundStyle(WCTheme.obsidian)
                            Spacer()
                            Text("\(store.savedPlaces.count) Saved")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(WCTheme.secondaryInk)
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 10)

                        LazyVStack(spacing: 18) {
                            ForEach(store.savedPlaces) { place in
                                PlaceCardView(
                                    place: place,
                                    onTapCard: { selectedPlaceForDetail = place },
                                    onQuickAdd: { selectedPlaceForQuickAdd = place }
                                )
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .padding(.bottom, 100)
                }
            }
        }
        .sheet(item: $selectedPlaceForDetail) { place in
            PlaceDetailSheet(
                place: place,
                onAddToTrip: {
                    selectedPlaceForDetail = nil
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                        selectedPlaceForQuickAdd = place
                    }
                }
            )
        }
        .sheet(item: $selectedPlaceForQuickAdd) { place in
            AddToItinerarySheet(place: place)
        }
    }
}
