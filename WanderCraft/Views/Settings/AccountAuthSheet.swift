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
    @State private var showSetupSteps: Bool = false
    @State private var showGoogleCloudSheet: Bool = false
    @FocusState private var isClientIDFieldFocused: Bool

    private let appBundleID = "com.tszwaihui.wandercraft.travel"

    var body: some View {
        @Bindable var bindableStore = store

        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    freeForeverBanner

                    if let user = store.currentUser {
                        signedInProfileCard(user: user)
                    } else {
                        signedOutLoginCard(clientIDBinding: $bindableStore.googleClientID)
                    }

                    setupGuideCard(clientIDBinding: $bindableStore.googleClientID)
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
            .sheet(isPresented: $showGoogleCloudSheet) {
                if let url = URL(string: "https://console.cloud.google.com/apis/credentials") {
                    InAppWebReaderSheet(url: url)
                        .ignoresSafeArea()
                }
            }
        }
    }

    // MARK: - $0 Free Reassurance Banner

    private var freeForeverBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Color(red: 0.14, green: 0.62, blue: 0.36))

            VStack(alignment: .leading, spacing: 3) {
                Text("$0 Free Forever · No Credit Card Needed")
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(WCTheme.obsidian)
                Text("Sign in with Google uses standard Google OAuth 2.0 + PKCE. You do NOT need Google Cloud Free Trial or Billing enabled.")
                    .font(.system(size: 12))
                    .foregroundStyle(WCTheme.secondaryInk)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(red: 0.90, green: 0.98, blue: 0.93))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color(red: 0.14, green: 0.62, blue: 0.36).opacity(0.22), lineWidth: 1)
        )
    }

    // MARK: - Signed-In Profile Card

    private func signedInProfileCard(user: GoogleUserProfile) -> some View {
        VStack(spacing: 16) {
            HStack(spacing: 14) {
                GoogleUserAvatarBadge(user: user, size: 60)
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

    // MARK: - Signed-Out Login Card

    private func signedOutLoginCard(clientIDBinding: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Keep Your Trips Tied to Your Account")
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundStyle(WCTheme.obsidian)

                Text("Sign in with your Google Account using native iOS OAuth 2.0 + PKCE. Any trips you already planned as a guest are automatically preserved.")
                    .font(.system(size: 13))
                    .foregroundStyle(WCTheme.secondaryInk)
            }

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

    // MARK: - 1-Minute Free Google iOS Client ID Setup Card

    private func setupGuideCard(clientIDBinding: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Google iOS OAuth Client ID ($0 Free)", systemImage: "key.radiowaves.forward.fill")
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(WCTheme.obsidian)
                Spacer()
                Button(showSetupSteps ? "Hide Guide" : "1-Min Guide") {
                    withAnimation(.snappy) {
                        showSetupSteps.toggle()
                    }
                }
                .font(.caption.weight(.bold))
                .foregroundStyle(Color(red: 0.26, green: 0.52, blue: 0.96))
            }

            HStack(spacing: 8) {
                TextField("Paste YOUR_ID.apps.googleusercontent.com", text: clientIDBinding)
                    .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($isClientIDFieldFocused)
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
            .frame(height: 42)
            .background(WCTheme.subtlePill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            HStack(spacing: 8) {
                Button {
                    UIPasteboard.general.string = appBundleID
                    store.showToast("Copied Bundle ID!")
                } label: {
                    Label("Copy Bundle ID", systemImage: "doc.on.doc")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .padding(.horizontal, 12)
                        .frame(height: 34)
                        .background(WCTheme.subtlePill, in: Capsule())
                        .foregroundStyle(WCTheme.obsidian)
                }
                .buttonStyle(.plain)

                Button {
                    showGoogleCloudSheet = true
                } label: {
                    Label("Open Google Credentials", systemImage: "globe")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .padding(.horizontal, 12)
                        .frame(height: 34)
                        .background(WCTheme.obsidian.opacity(0.08), in: Capsule())
                        .foregroundStyle(WCTheme.obsidian)
                }
                .buttonStyle(.plain)
            }

            if showSetupSteps || !store.hasGoogleClientID {
                VStack(alignment: .leading, spacing: 8) {
                    Text("How to get your free iOS Client ID (no billing needed):")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(WCTheme.obsidian)

                    stepRow(num: "1", text: "Close any Google Cloud Free Trial / Billing page — go straight to **APIs & Services → Credentials**.")
                    stepRow(num: "2", text: "Tap **+ Create Credentials → OAuth client ID** (if prompted for Consent Screen, enter \"WanderCraft\" & your email — takes 20s, $0).")
                    stepRow(num: "3", text: "Select Application type **iOS**, paste Bundle ID **\(appBundleID)**, tap Create, and paste the `.apps.googleusercontent.com` ID above!")
                }
                .padding(12)
                .background(WCTheme.subtlePill.opacity(0.65), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color.white)
                .shadow(color: .black.opacity(0.05), radius: 12, y: 5)
        )
    }

    private func stepRow(num: String, text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(num)
                .font(.system(size: 10.5, weight: .black, design: .rounded))
                .frame(width: 18, height: 18)
                .background(WCTheme.obsidian, in: Circle())
                .foregroundStyle(.white)
            Text(text)
                .font(.system(size: 11.5))
                .foregroundStyle(WCTheme.secondaryInk)
        }
    }

    private func handleGoogleSignInTap() {
        authErrorMessage = nil
        store.savePreferencesAndKey()

        guard store.hasGoogleClientID else {
            withAnimation(.snappy) {
                showSetupSteps = true
                authErrorMessage = "Paste your free Google iOS Client ID below first (100% free, no credit card needed)."
            }
            isClientIDFieldFocused = true
            return
        }

        Task {
            do {
                try await store.signInWithGoogle()
                authErrorMessage = nil
            } catch GoogleAuthError.cancelled {
                // User dismissed sheet deliberately; keep clean
            } catch {
                authErrorMessage = error.localizedDescription
            }
        }
    }
}
