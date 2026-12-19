import SwiftUI

struct SettingsView: View {
    @Environment(TravelStore.self) private var store

    @State private var showAPIKey: Bool = false
    @State private var showFlightKey: Bool = false
    @State private var isTestingKey: Bool = false
    @State private var testStatusMessage: String? = nil
    @State private var testSucceeded: Bool = false
    @State private var showInAppAIStudio: Bool = false
    @State private var showInAppOpenRouter: Bool = false
    @State private var showInAppAirLabs: Bool = false
    @State private var showAccountSheet: Bool = false

    var body: some View {
        @Bindable var bindableStore = store

        NavigationStack {
            Form {
                // Account & Zero-Cost Sign in with Google
                Section {
                    if let user = store.currentUser {
                        Button {
                            showAccountSheet = true
                        } label: {
                            HStack(spacing: 12) {
                                GoogleUserAvatarBadge(user: user, size: 44)

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 5) {
                                        Text(user.name)
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(.primary)
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.caption2)
                                            .foregroundStyle(.green)
                                    }
                                    Text(user.email.isEmpty ? "Google Account Connected" : user.email)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                Text("Manage")
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Color.secondary.opacity(0.12), in: Capsule())
                                    .foregroundStyle(.primary)
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Button {
                            showAccountSheet = true
                        } label: {
                            HStack(spacing: 12) {
                                GoogleGLogoMark(size: 20)
                                    .frame(width: 40, height: 40)
                                    .background(WCTheme.subtlePill, in: RoundedRectangle(cornerRadius: 12))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Sign in with Google")
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(.primary)
                                    Text("$0 Free forever · No credit card · Preserves guest trips")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text("Account (Free Google Sign-In)")
                }

                // Status Banner
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: store.isRealLLMActive ? "brain.head.profile.fill" : "sparkles.rectangle.stack.fill")
                            .font(.title2)
                            .foregroundStyle(store.isRealLLMActive ? .green : .orange)
                            .frame(width: 42, height: 42)
                            .background(
                                (store.isRealLLMActive ? Color.green : Color.orange).opacity(0.14),
                                in: RoundedRectangle(cornerRadius: 12)
                            )

                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.isRealLLMActive
                                 ? "Real LLM Active: \(store.activeAIBadgeTitle)"
                                 : "Maps + Wikipedia Mode (Enable LLM Below)")
                                .font(.subheadline.weight(.bold))
                            Text(store.isRealLLMActive
                                 ? "Itinerary planning uses genuine LLM reasoning combined with geo-verified local spots and live FlightAware flight radar."
                                 : "Enable Apple Intelligence in iOS Settings (iPhone 15 Pro / 16 / 17) or add a $0 free OpenRouter key below (works natively in Hong Kong without VPN).")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                // Traveler DNA (Boosts Recommendation Match %)
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Favorite Travel Vibes")
                            .font(.subheadline.weight(.semibold))

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], spacing: 8) {
                            ForEach(PlaceCategory.allCases) { cat in
                                let isSelected = store.preferences.favoriteCategories.contains(cat)
                                Button {
                                    toggleCategory(cat)
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: cat.icon)
                                            .font(.caption.weight(.bold))
                                        Text(cat.rawValue)
                                            .font(.caption.weight(.semibold))
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 9)
                                    .padding(.horizontal, 8)
                                    .background(
                                        isSelected ? cat.accentColor.opacity(0.18) : Color.secondary.opacity(0.1),
                                        in: RoundedRectangle(cornerRadius: 10)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .strokeBorder(isSelected ? cat.accentColor : .clear, lineWidth: 1.5)
                                    )
                                    .foregroundStyle(isSelected ? cat.accentColor : .primary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.vertical, 4)

                    Picker("Itinerary Pace", selection: $bindableStore.preferences.pace) {
                        ForEach(TravelPace.allCases) { pace in
                            Text(pace.rawValue).tag(pace)
                        }
                    }
                    .onChange(of: store.preferences.pace) { _, _ in
                        store.savePreferencesAndKey()
                    }

                    Picker("Preferred Budget", selection: $bindableStore.preferences.preferredBudget) {
                        ForEach(BudgetLevel.allCases) { level in
                            Text(level.label).tag(level)
                        }
                    }
                    .onChange(of: store.preferences.preferredBudget) { _, _ in
                        store.savePreferencesAndKey()
                    }
                } header: {
                    Text("Traveler DNA (Personalizes Match %)")
                } footer: {
                    Text("Your selections immediately recalculate the % Match score on every spot in Explore.")
                }

                // AI API Key Configuration
                Section {
                    Picker("AI Provider", selection: $bindableStore.preferences.aiProvider) {
                        ForEach(AIProvider.allCases) { provider in
                            Text(provider.rawValue).tag(provider)
                        }
                    }
                    .onChange(of: store.preferences.aiProvider) { _, newProvider in
                        store.preferences.aiModelName = newProvider.defaultModel
                        store.preferences.openAIBaseURL = newProvider.defaultBaseURL
                        store.savePreferencesAndKey()
                    }

                    if store.preferences.aiProvider == .appleIntelligence {
                        HStack(spacing: 8) {
                            Image(systemName: AITravelService.isAppleIntelligenceAvailable ? "checkmark.seal.fill" : "info.circle.fill")
                                .foregroundStyle(AITravelService.isAppleIntelligenceAvailable ? .green : .orange)
                            Text(AITravelService.isAppleIntelligenceAvailable
                                 ? "Apple Intelligence On-Device Foundation LLM is ready ($0, No Key, Works in Hong Kong)."
                                 : "Apple Intelligence is currently off or unsupported on this device. Turn on Apple Intelligence in iOS Settings, or switch AI Provider above to 'OpenRouter (HK Free Cloud AI)'.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        HStack {
                            if showAPIKey {
                                TextField("Paste API Key...", text: $bindableStore.apiKey)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                            } else {
                                SecureField("Paste API Key...", text: $bindableStore.apiKey)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                            }

                            Button {
                                showAPIKey.toggle()
                            } label: {
                                Image(systemName: showAPIKey ? "eye.slash.fill" : "eye.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .onChange(of: store.apiKey) { _, _ in
                            store.savePreferencesAndKey()
                        }

                        HStack {
                            Text("Model")
                            Spacer()
                            TextField("Model ID", text: $bindableStore.preferences.aiModelName)
                                .multilineTextAlignment(.trailing)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .foregroundStyle(.secondary)
                        }
                        .onChange(of: store.preferences.aiModelName) { _, _ in
                            store.savePreferencesAndKey()
                        }

                        if store.preferences.aiProvider == .openAI {
                            HStack {
                                Text("Base URL")
                                Spacer()
                                TextField("https://api.openai.com/v1", text: $bindableStore.preferences.openAIBaseURL)
                                    .multilineTextAlignment(.trailing)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .foregroundStyle(.secondary)
                            }
                            .onChange(of: store.preferences.openAIBaseURL) { _, _ in
                                store.savePreferencesAndKey()
                            }
                        }

                        if !store.hasAPIKey && store.preferences.aiProvider == .openRouter {
                            Button {
                                showInAppOpenRouter = true
                            } label: {
                                Label("Get $0 Free OpenRouter Key (Works in HK, No VPN)", systemImage: "globe")
                                    .font(.subheadline.weight(.semibold))
                            }
                        }

                        if !store.hasAPIKey && store.preferences.aiProvider == .gemini {
                            Button {
                                showInAppAIStudio = true
                            } label: {
                                Label("Open Google AI Studio (Requires Supported Region)", systemImage: "globe")
                                    .font(.subheadline.weight(.semibold))
                            }
                        }
                    }

                    Button {
                        runConnectionTest()
                    } label: {
                        HStack {
                            if isTestingKey {
                                ProgressView()
                                    .padding(.trailing, 6)
                                Text("Testing AI Engine...")
                            } else {
                                Image(systemName: "checkmark.shield.fill")
                                Text("Test Live AI Engine")
                            }
                        }
                        .fontWeight(.semibold)
                    }
                    .disabled((store.preferences.aiProvider != .appleIntelligence && !store.hasAPIKey) || isTestingKey)

                    if store.hasAPIKey {
                        Button(role: .destructive) {
                            store.apiKey = ""
                            testStatusMessage = nil
                            store.savePreferencesAndKey()
                            store.showToast("API Key Cleared")
                        } label: {
                            Text("Clear Saved API Key")
                        }
                    }

                    if let msg = testStatusMessage {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: testSucceeded ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .foregroundStyle(testSucceeded ? .green : .red)
                            Text(msg)
                                .font(.caption)
                                .foregroundStyle(testSucceeded ? Color.secondary : Color.red)
                        }
                    }
                } header: {
                    Text("AI Engine (Apple Intelligence + HK Cloud LLMs)")
                } footer: {
                    Text("Note: Google AI Studio blocks Hong Kong IPs without VPN. On iPhone 15 Pro / 16 / 17+, built-in Apple Intelligence LLM works natively ($0, no key). For Cloud AI in Hong Kong, select 'OpenRouter (HK Free Cloud AI)' to run Gemma 4 31B & GLM 5.3 for free.")
                }

                // Live Flight Schedule API Key (Optional)
                Section {
                    HStack {
                        if showFlightKey {
                            TextField("Optional AirLabs Flight API Key...", text: $bindableStore.flightAPIKey)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        } else {
                            SecureField("Optional AirLabs Flight API Key...", text: $bindableStore.flightAPIKey)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }

                        Button {
                            showFlightKey.toggle()
                        } label: {
                            Image(systemName: showFlightKey ? "eye.slash.fill" : "eye.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .onChange(of: store.flightAPIKey) { _, _ in
                        store.savePreferencesAndKey()
                    }

                    if !store.hasFlightAPIKey {
                        Button {
                            showInAppAirLabs = true
                        } label: {
                            Label("Get Optional Free AirLabs Flight Key (In-App)", systemImage: "airplane.circle")
                                .font(.subheadline.weight(.semibold))
                        }
                    } else {
                        Button(role: .destructive) {
                            store.flightAPIKey = ""
                            store.savePreferencesAndKey()
                            store.showToast("Flight API Key Cleared")
                        } label: {
                            Text("Clear Flight API Key")
                        }
                    }
                } header: {
                    Text("Live Global Flight Radar (FlightAware + AirLabs)")
                } footer: {
                    Text("Connected directly to live FlightAware global radar (works without keys for worldwide flights, returning real local airport times, Terminals, Gates & Aircraft). Optional AirLabs key adds extra backup schedule telemetry.")
                }

                // App Version & Build Info
                Section("About & Version") {
                    LabeledContent(
                        "App Version",
                        value: "v\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.5.0")"
                    )
                    LabeledContent(
                        "Build Number",
                        value: "#\(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "5")"
                    )
                    LabeledContent("GitHub Repo", value: "tszzz72/Travel-App")
                }

                Section {} footer: {
                    EmptyView()
                        .padding(.bottom, 70)
                }
            }
            .scrollContentBackground(.hidden)
            .background(WCTheme.canvas)
            .navigationTitle("AI Engine & DNA")
            .sheet(isPresented: $showInAppAIStudio) {
                if let url = URL(string: "https://aistudio.google.com/apikey") {
                    InAppWebReaderSheet(url: url)
                        .ignoresSafeArea()
                }
            }
            .sheet(isPresented: $showInAppOpenRouter) {
                if let url = URL(string: "https://openrouter.ai/settings/keys") {
                    InAppWebReaderSheet(url: url)
                        .ignoresSafeArea()
                }
            }
            .sheet(isPresented: $showInAppAirLabs) {
                if let url = URL(string: "https://airlabs.co") {
                    InAppWebReaderSheet(url: url)
                        .ignoresSafeArea()
                }
            }
            .sheet(isPresented: $showAccountSheet) {
                AccountAuthSheet()
            }
        }
    }

    private func toggleCategory(_ cat: PlaceCategory) {
        if let idx = store.preferences.favoriteCategories.firstIndex(of: cat) {
            if store.preferences.favoriteCategories.count > 1 {
                store.preferences.favoriteCategories.remove(at: idx)
            }
        } else {
            store.preferences.favoriteCategories.append(cat)
        }
        store.savePreferencesAndKey()
    }

    private func runConnectionTest() {
        store.savePreferencesAndKey()
        Task {
            isTestingKey = true
            testStatusMessage = nil
            defer { isTestingKey = false }
            do {
                let reply = try await AITravelService.shared.testConnection(
                    preferences: store.preferences,
                    apiKey: store.apiKey
                )
                testSucceeded = true
                testStatusMessage = reply
            } catch {
                testSucceeded = false
                testStatusMessage = error.localizedDescription
            }
        }
    }
}
