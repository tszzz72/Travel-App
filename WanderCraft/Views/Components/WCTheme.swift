import SwiftUI
import UIKit
import CoreLocation

@MainActor
final class LocationPermissionHelper {
    static let shared = LocationPermissionHelper()
    private let manager = CLLocationManager()

    func requestIfNeeded() {
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
    }
}

enum WCTheme {
    // Editorial Surfaces (Image 1 & Image 3)
    static let canvas = Color(red: 0.965, green: 0.965, blue: 0.957)      // #F6F6F4 warm alabaster
    static let card = Color.white                                          // #FFFFFF pure card
    static let subtlePill = Color(red: 0.945, green: 0.949, blue: 0.961)   // #F1F2F5 cool pill gray
    static let warmCream = Color(red: 0.929, green: 0.914, blue: 0.878)    // #EDE9E0 Image 2 bento footer

    // Ink & Primary CTA
    static let obsidian = Color(red: 0.082, green: 0.094, blue: 0.125)     // #151820 deep charcoal CTA
    static let secondaryInk = Color(red: 0.42, green: 0.44, blue: 0.49)

    // Playful Sticker Accents (Image 2)
    static let mintSticker = Color(red: 0.31, green: 0.91, blue: 0.59)     // #4FE896 neon mint price sticker
    static let skySticker = Color(red: 0.38, green: 0.76, blue: 0.97)      // #61C2F7 blue ribbon
    static let lavenderSticker = Color(red: 0.71, green: 0.58, blue: 0.98) // #B594FA purple map ribbon
    static let coralSticker = Color(red: 0.95, green: 0.48, blue: 0.49)    // #F27A7D coral map ribbon
    static let lemonSticker = Color(red: 0.96, green: 0.91, blue: 0.35)    // #F5E859 yellow map ribbon
    static let blushHeader = Color(red: 0.98, green: 0.88, blue: 0.97)     // soft blush tint

    static let starGold = Color(red: 0.97, green: 0.68, blue: 0.16)
}

/// Fast memory + disk cached image view with rich atmospheric fallback art
struct TravelPhotoView: View {
    let urlString: String?
    let category: PlaceCategory
    var title: String = ""

    @State private var loadedImage: UIImage? = nil

    private static let cache = NSCache<NSString, UIImage>()

    var body: some View {
        Color.clear
            .overlay {
                ZStack {
                    atmosphericFallback

                    if let img = loadedImage {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFill()
                            .transition(.opacity.animation(.easeOut(duration: 0.25)))
                    }
                }
            }
            .clipped()
            .task(id: urlString) {
                await loadPhoto()
            }
    }

    private var atmosphericFallback: some View {
        ZStack {
            LinearGradient(
                colors: gradientPalette(for: category),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle()
                .fill(.white.opacity(0.14))
                .frame(width: 120, height: 120)
                .blur(radius: 20)
                .offset(x: 40, y: -30)

            Image(systemName: category.icon)
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(.white.opacity(0.32))
        }
    }

    private func gradientPalette(for category: PlaceCategory) -> [Color] {
        switch category {
        case .food:
            return [Color(red: 0.88, green: 0.43, blue: 0.22), Color(red: 0.55, green: 0.19, blue: 0.15)]
        case .photoSpot:
            return [Color(red: 0.24, green: 0.34, blue: 0.65), Color(red: 0.85, green: 0.44, blue: 0.52)]
        case .hiddenGem:
            return [Color(red: 0.20, green: 0.42, blue: 0.38), Color(red: 0.11, green: 0.21, blue: 0.26)]
        case .culture:
            return [Color(red: 0.42, green: 0.28, blue: 0.24), Color(red: 0.18, green: 0.15, blue: 0.19)]
        case .nature:
            return [Color(red: 0.18, green: 0.52, blue: 0.44), Color(red: 0.09, green: 0.27, blue: 0.24)]
        case .cafeShopping:
            return [Color(red: 0.62, green: 0.46, blue: 0.34), Color(red: 0.32, green: 0.22, blue: 0.17)]
        }
    }

    private func loadPhoto() async {
        guard let urlString, !urlString.isEmpty, let url = URL(string: urlString) else { return }
        if let cached = Self.cache.object(forKey: urlString as NSString) {
            self.loadedImage = cached
            return
        }
        do {
            var request = URLRequest(url: url)
            request.cachePolicy = .returnCacheDataElseLoad
            request.timeoutInterval = 15
            let (data, _) = try await URLSession.shared.data(for: request)
            if let uiImg = UIImage(data: data) {
                Self.cache.setObject(uiImg, forKey: urlString as NSString)
                await MainActor.run {
                    self.loadedImage = uiImg
                }
            }
        } catch {
            // Silently keep atmospheric fallback if offline
        }
    }
}

/// Glowing 3D emerald orb inspired by Image 1's AI Insider Tip bar
struct GlowingEmeraldOrb: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 0.78, green: 0.99, blue: 0.84),
                            Color(red: 0.22, green: 0.78, blue: 0.44),
                            Color(red: 0.11, green: 0.55, blue: 0.31)
                        ],
                        center: .topLeading,
                        startRadius: 2,
                        endRadius: 22
                    )
                )
                .frame(width: 26, height: 26)
                .shadow(color: Color(red: 0.22, green: 0.78, blue: 0.44).opacity(0.45), radius: 6, y: 3)

            Circle()
                .fill(.white.opacity(0.65))
                .frame(width: 7, height: 7)
                .blur(radius: 1)
                .offset(x: -5, y: -5)
        }
    }
}
