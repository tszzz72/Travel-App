import SwiftUI
import UIKit

/// Compact Google user avatar / guest profile badge used in headers and settings
struct GoogleUserAvatarBadge: View {
    let user: GoogleUserProfile?
    var size: CGFloat = 30

    var body: some View {
        if let user {
            if let pic = user.pictureURL, let url = URL(string: pic) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFill()
                    default:
                        initialsCircle(user.initials)
                    }
                }
                .frame(width: size, height: size)
                .clipShape(Circle())
                .overlay(
                    Circle()
                        .strokeBorder(Color.white, lineWidth: 1.5)
                )
            } else {
                initialsCircle(user.initials)
            }
        } else {
            ZStack {
                Circle()
                    .fill(Color.white)
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: size * 0.68, weight: .semibold))
                    .foregroundStyle(WCTheme.obsidian)
            }
            .frame(width: size, height: size)
        }
    }

    private func initialsCircle(_ initials: String) -> some View {
        ZStack {
            Circle()
                .fill(WCTheme.obsidian)
            Text(initials)
                .font(.system(size: size * 0.40, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
    }
}

/// Editorial four-color Google "G" emblem
struct GoogleGLogoMark: View {
    var size: CGFloat = 20

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.white)
                .frame(width: size + 6, height: size + 6)

            Text("G")
                .font(.system(size: size * 0.88, weight: .heavy, design: .rounded))
                .foregroundStyle(
                    AngularGradient(
                        colors: [
                            Color(red: 0.26, green: 0.52, blue: 0.96), // Google Blue
                            Color(red: 0.20, green: 0.66, blue: 0.33), // Google Green
                            Color(red: 0.98, green: 0.74, blue: 0.02), // Google Yellow
                            Color(red: 0.92, green: 0.26, blue: 0.21), // Google Red
                            Color(red: 0.26, green: 0.52, blue: 0.96)
                        ],
                        center: .center
                    )
                )
        }
    }
}

struct AccountAuthSheet: View {
    @Environment(TravelStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var authErrorMessage: String? = nil
    @State private var showAdvancedOverride: Bool = false

    var body: some View {
        @Bindable var bindableStore = store

        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    if let user = store.currentUser {
                        signedInProfileCard(user: user)
                    } else {
                        signedOutLoginCard
                    }

                    advancedClientIDSection(clientIDBinding: $bindableStore.googleClientID)
                }
                .padding(18)
                .padding(.bottom, 28)
            }
            .background(WCTheme.canvas.ignoresSafeArea())
            .navigationTitle(store.isSignedIn ? "Your Account" : "Sign in with Google")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(WCTheme.obsidian)
                }
            }
        }
    }

    // MARK: - Signed-In Profile Card

    private func signedInProfileCard(user: GoogleUserProfile) -> some View {
        VStack(spacing: 16) {
            HStack(spacing: 14) {
                GoogleUserAvatarBadge(user: user, size: 62)
                    .shadow(color: .black.opacity(0.08), radius: 8, y: 3)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(user.name)
                            .font(.system(size: 19, weight: .bold, design: .rounded))
                            .foregroundStyle(WCTheme.obsidian)
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.green)
                    }

                    if !user.email.isEmpty {
                        Text(user.email)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(WCTheme.secondaryInk)
                    }

                    Text("Google Account Connected")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(WCTheme.mintSticker.opacity(0.25), in: Capsule())
                        .foregroundStyle(WCTheme.obsidian)
                }

                Spacer()
            }

            Divider()

            HStack(spacing: 12) {
                accountStatPill(title: "Saved Trips", value: "\(store.trips.count)", icon: "suitcase.rolling.fill")
                accountStatPill(title: "Bookmarks", value: "\(store.savedPlaceIDs.count)", icon: "bookmark.fill")
            }

            Button(role: .destructive) {
                store.signOutGoogle()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "rectangle.portrait.and.arrow.right")
                    Text("Sign Out")
                }
                .font(.system(size: 14.5, weight: .bold, design: .rounded))
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(Color.red.opacity(0.10), in: Capsule())
                .foregroundStyle(.red)
            }
            .buttonStyle(.plain)
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.06), radius: 14, y: 6)
        )
    }

    private func accountStatPill(title: String, value: String, icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(WCTheme.obsidian)
                .frame(width: 34, height: 34)
                .background(WCTheme.subtlePill, in: Circle())

            VStack(alignment: .leading, spacing: 1) {
                Text(value)
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundStyle(WCTheme.obsidian)
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(WCTheme.secondaryInk)
            }
            Spacer(minLength: 0)
        }
        .padding(11)
        .background(WCTheme.subtlePill.opacity(0.65), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
    }

    // MARK: - Clean 1-Tap Signed-Out Login Card

    private var signedOutLoginCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                GoogleGLogoMark(size: 24)
                    .shadow(color: .black.opacity(0.06), radius: 6, y: 2)

                VStack(alignment: .leading, spacing: 2) {
                    Text("WanderCraft Account")
                        .font(.system(size: 19, weight: .heavy, design: .rounded))
                        .foregroundStyle(WCTheme.obsidian)
                    Text("1-tap sign in · Preserves all your existing trips")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(WCTheme.secondaryInk)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                benefitRow(icon: "suitcase.rolling.fill", text: "Binds your itineraries & saved spots to your Google profile")
                benefitRow(icon: "lock.shield.fill", text: "Secure iOS OAuth 2.0 + PKCE authentication inside the app")
                benefitRow(icon: "checkmark.seal.fill", text: "100% free — any guest trips you created are automatically merged")
            }
            .padding(14)
            .background(WCTheme.subtlePill.opacity(0.65), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            if let authErrorMessage {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text(authErrorMessage)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(WCTheme.obsidian)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            Button {
                handleGoogleSignInTap()
            } label: {
                HStack(spacing: 12) {
                    if store.isSigningIn {
                        ProgressView()
                            .tint(.white)
                    } else {
                        GoogleGLogoMark(size: 18)
                    }
                    Text(store.isSigningIn ? "Connecting to Google..." : "Continue with Google")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(WCTheme.obsidian, in: Capsule())
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.14), radius: 12, y: 5)
            }
            .buttonStyle(.plain)
            .disabled(store.isSigningIn)
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.06), radius: 14, y: 6)
        )
    }

    private func benefitRow(icon: String, text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(WCTheme.obsidian)
                .frame(width: 20)
            Text(text)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(WCTheme.obsidian)
        }
    }

    // MARK: - Optional Collapsed Developer Override

    private func advancedClientIDSection(clientIDBinding: Binding<String>) -> some View {
        DisclosureGroup(isExpanded: $showAdvancedOverride) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Built-in WanderCraft iOS Client ID is active automatically. Only fill below if you want to override it with another Google Cloud project:")
                    .font(.caption)
                    .foregroundStyle(WCTheme.secondaryInk)
                    .padding(.top, 6)

                HStack(spacing: 8) {
                    TextField("Optional custom .apps.googleusercontent.com", text: clientIDBinding)
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onChange(of: store.googleClientID) { _, _ in
                            store.savePreferencesAndKey()
                        }

                    if !store.googleClientID.isEmpty {
                        Button {
                            store.googleClientID = ""
                            store.savePreferencesAndKey()
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .frame(height: 40)
                .background(WCTheme.subtlePill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
        } label: {
            Text("Advanced OAuth Settings (Built-in Client ID Active)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(WCTheme.secondaryInk)
        }
        .padding(.horizontal, 6)
    }

    private func handleGoogleSignInTap() {
        authErrorMessage = nil
        store.savePreferencesAndKey()

        Task {
            do {
                try await store.signInWithGoogle()
                authErrorMessage = nil
            } catch GoogleAuthError.cancelled {
                // User closed login sheet intentionally
            } catch {
                authErrorMessage = error.localizedDescription
            }
        }
    }
}
