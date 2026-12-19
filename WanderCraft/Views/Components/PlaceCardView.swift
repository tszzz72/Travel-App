import SwiftUI

struct PlaceCardView: View {
    @Environment(TravelStore.self) private var store
    let place: RecommendedPlace
    let onTapCard: () -> Void
    let onQuickAdd: () -> Void

    var body: some View {
        let matchScore = store.personalizedScore(for: place)
        let isSaved = store.isSaved(place)
        let inTrip = store.isPlaceInAnyTrip(place)

        VStack(alignment: .leading, spacing: 12) {
            // Clean Photo Header
            ZStack(alignment: .top) {
                TravelPhotoView(urlString: place.resolvedPhotoURL, category: place.category, title: place.name)
                    .frame(height: 184)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                HStack {
                    Text("\(matchScore)% Match")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.94), in: Capsule())
                        .foregroundStyle(WCTheme.obsidian)

                    Spacer()

                    Button {
                        store.toggleSaved(place)
                    } label: {
                        Image(systemName: isSaved ? "heart.fill" : "heart")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(isSaved ? .pink : WCTheme.obsidian)
                            .frame(width: 36, height: 36)
                            .background(Color.white.opacity(0.94), in: Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(12)
            }

            // Title + Star Rating
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(place.name)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(WCTheme.obsidian)
                    .lineLimit(1)

                Spacer()

                HStack(spacing: 3) {
                    Image(systemName: "star.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(WCTheme.starGold)
                    Text(String(format: "%.1f", place.rating))
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(WCTheme.obsidian)
                }
            }

            // Single Clean Subtitle Line
            Text("\(place.category.rawValue) · \(place.neighborhood), \(place.city)")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(WCTheme.secondaryInk)
                .lineLimit(1)

            // Concise Summary
            Text(place.summary)
                .font(.system(size: 13.5))
                .foregroundStyle(WCTheme.secondaryInk)
                .lineLimit(2)

            // Simple Action Footer
            HStack(alignment: .center) {
                Label(place.bestTimeToVisit, systemImage: "clock")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(WCTheme.secondaryInk)
                    .lineLimit(1)

                Spacer()

                Button(action: onQuickAdd) {
                    HStack(spacing: 5) {
                        Image(systemName: inTrip ? "checkmark" : "plus")
                            .font(.system(size: 12, weight: .bold))
                        Text(inTrip ? "In Trip" : "Add to Trip")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 38)
                    .background(
                        Capsule()
                            .fill(inTrip ? Color(red: 0.14, green: 0.56, blue: 0.34) : WCTheme.obsidian)
                    )
                    .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 2)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(WCTheme.card)
                .shadow(color: .black.opacity(0.05), radius: 14, y: 6)
        )
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onTapGesture(perform: onTapCard)
    }
}
