import SwiftUI

struct ContentView: View {
    @Environment(TravelStore.self) private var store

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch store.selectedTab {
                case 0:
                    AIPlannerHomeView()
                case 1:
                    TripsView()
                default:
                    SettingsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            VStack(spacing: 10) {
                if let toast = store.activeToast {
                    HStack(spacing: 10) {
                        GlowingEmeraldOrb()
                            .scaleEffect(0.75)
                        Text(toast)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(WCTheme.obsidian)
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 11)
                    .background(
                        Capsule()
                            .fill(Color.white)
                            .shadow(color: .black.opacity(0.12), radius: 16, y: 6)
                    )
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                floatingBottomDock
            }
            .padding(.bottom, 6)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    private var floatingBottomDock: some View {
        HStack(spacing: 6) {
            dockButton(tab: 0, icon: "sparkles", label: "AI Research")
            dockButton(tab: 1, icon: "map.fill", label: "My Trips")
            dockButton(tab: 2, icon: "slider.horizontal.3", label: "AI Engine")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            Capsule()
                .fill(.ultraThinMaterial)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(0.9))
                )
                .shadow(color: .black.opacity(0.10), radius: 20, y: 8)
        )
        .overlay(
            Capsule()
                .strokeBorder(Color.black.opacity(0.06), lineWidth: 1)
        )
        .padding(.horizontal, 14)
    }

    private func dockButton(tab: Int, icon: String, label: String) -> some View {
        let isSelected = store.selectedTab == tab
        return Button {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                store.selectedTab = tab
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 13.5, weight: .bold))
                Text(label)
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
            .padding(.horizontal, 11)
            .frame(height: 40)
            .background(
                Capsule()
                    .fill(isSelected ? WCTheme.obsidian : Color.clear)
            )
            .foregroundStyle(isSelected ? .white : WCTheme.obsidian.opacity(0.75))
        }
        .buttonStyle(.plain)
    }
}
