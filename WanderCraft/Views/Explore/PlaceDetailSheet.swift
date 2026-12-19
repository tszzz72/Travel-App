import SwiftUI
import MapKit

struct PlaceDetailSheet: View {
    @Environment(TravelStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let place: RecommendedPlace
    let onAddToTrip: () -> Void

    @State private var showFullInAppMap: Bool = false

    var body: some View {
        let matchScore = store.personalizedScore(for: place)
        let isSaved = store.isSaved(place)

        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    // Hero Photo Banner
                    ZStack(alignment: .bottomLeading) {
                        TravelPhotoView(urlString: place.resolvedPhotoURL, category: place.category, title: place.name)
                            .frame(height: 240)
                            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

                        LinearGradient(
                            colors: [.clear, .black.opacity(0.68)],
                            startPoint: .center,
                            endPoint: .bottom
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

                        HStack(alignment: .bottom) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(place.neighborhood) · \(place.city)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white.opacity(0.88))
                                Text(place.name)
                                    .font(.system(size: 24, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                            }
                            Spacer()
                            Text("\(matchScore)% Match")
                                .font(.caption.weight(.heavy))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .background(WCTheme.mintSticker, in: Capsule())
                                .foregroundStyle(WCTheme.obsidian)
                        }
                        .padding(16)
                    }

                    // Glowing Emerald Orb Insider Tip Pill (Image 1 aesthetic!)
                    HStack(alignment: .center, spacing: 12) {
                        GlowingEmeraldOrb()
                        Text(place.insiderTip)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(WCTheme.obsidian)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(Color.white)
                            .shadow(color: .black.opacity(0.06), radius: 12, y: 4)
                    )

                    // Quick Metrics Grid
                    HStack(spacing: 10) {
                        metricTile(
                            title: "Rating",
                            value: String(format: "★ %.1f", place.rating),
                            subtitle: "\(place.reviewCount) reviews"
                        )
                        metricTile(
                            title: "Best Time",
                            value: place.bestTimeToVisit,
                            subtitle: place.formattedDuration
                        )
                        metricTile(
                            title: "Budget",
                            value: place.priceLevel.rawValue,
                            subtitle: "~$\(Int(store.estimatedCost(for: place.priceLevel)))/visit"
                        )
                    }

                    // About Card
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Why Travelers Love It")
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(WCTheme.obsidian)
                        Text(place.summary)
                            .font(.subheadline)
                            .foregroundStyle(WCTheme.secondaryInk)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(place.tags, id: \.self) { tag in
                                    Text(tag)
                                        .font(.caption.weight(.semibold))
                                        .padding(.horizontal, 11)
                                        .padding(.vertical, 6)
                                        .background(WCTheme.subtlePill, in: Capsule())
                                        .foregroundStyle(WCTheme.obsidian)
                                }
                            }
                        }
                        .padding(.top, 4)
                    }
                    .padding(16)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                    // Interactive Mini Map with Photo Thumbnail Pin (Image 1 style)
                    Map(initialPosition: .region(
                        MKCoordinateRegion(
                            center: place.coordinate,
                            span: MKCoordinateSpan(latitudeDelta: 0.014, longitudeDelta: 0.014)
                        )
                    )) {
                        Annotation(place.name, coordinate: place.coordinate) {
                            TravelPhotoView(urlString: place.resolvedPhotoURL, category: place.category)
                                .frame(width: 48, height: 48)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(Color.white, lineWidth: 2.5)
                                )
                                .shadow(radius: 5)
                        }
                    }
                    .frame(height: 180)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(alignment: .bottomTrailing) {
                        Button {
                            showFullInAppMap = true
                        } label: {
                            Label("Full Map & Nearby", systemImage: "map.fill")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Color.white, in: Capsule())
                                .foregroundStyle(WCTheme.obsidian)
                                .shadow(color: .black.opacity(0.1), radius: 6, y: 2)
                        }
                        .padding(12)
                    }
                }
                .padding(18)
            }
            .background(WCTheme.canvas)
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 12) {
                    Button {
                        store.toggleSaved(place)
                    } label: {
                        Image(systemName: isSaved ? "heart.fill" : "heart")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(isSaved ? .pink : WCTheme.obsidian)
                            .frame(width: 52, height: 52)
                            .background(Color.white, in: Circle())
                            .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
                    }

                    Button(action: onAddToTrip) {
                        HStack(spacing: 10) {
                            Text("Add to Itinerary")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                            Image(systemName: "arrow.turn.up.right")
                                .font(.system(size: 12, weight: .black))
                                .foregroundStyle(WCTheme.obsidian)
                                .frame(width: 24, height: 24)
                                .background(Color.white, in: RoundedRectangle(cornerRadius: 6))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(WCTheme.obsidian, in: Capsule())
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.18), radius: 12, y: 5)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial)
            }
            .navigationTitle("Spot Overview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                        .foregroundStyle(WCTheme.obsidian)
                }
            }
            .fullScreenCover(isPresented: $showFullInAppMap) {
                InAppPlaceMapExplorerView(place: place, onAddToTrip: onAddToTrip)
            }
        }
    }

    private func metricTile(title: String, value: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(WCTheme.secondaryInk)
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(WCTheme.obsidian)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(WCTheme.secondaryInk)
                .lineLimit(1)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}
