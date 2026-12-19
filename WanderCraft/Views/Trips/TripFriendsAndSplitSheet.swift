import SwiftUI
import UIKit

enum FriendsSheetSection: String, CaseIterable, Identifiable {
    case buddies = "Buddies & Invite"
    case split = "Split & Budget"

    var id: String { rawValue }
}

/// Crisp circular avatar for a TripBuddy (supports Google photo URL or color-coded initials)
struct BuddyAvatarCircle: View {
    let buddy: TripBuddy
    var size: CGFloat = 32

    var body: some View {
        if let urlStr = buddy.avatarURL, let url = URL(string: urlStr) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let img):
                    img.resizable().scaledToFill()
                default:
                    initialsDot
                }
            }
            .frame(width: size, height: size)
            .clipShape(Circle())
            .overlay(Circle().strokeBorder(Color.white, lineWidth: 2))
        } else {
            initialsDot
        }
    }

    private var initialsDot: some View {
        ZStack {
            Circle()
                .fill(buddy.accentColor)
            Text(buddy.initials)
                .font(.system(size: size * 0.39, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .overlay(Circle().strokeBorder(Color.white, lineWidth: 2))
    }
}

/// Compact overlapping stack of buddy avatars used in TripsView & TripDetailView
struct OverlappingBuddyStack: View {
    let buddies: [TripBuddy]
    var size: CGFloat = 26
    var maxVisible: Int = 4

    var body: some View {
        HStack(spacing: -7) {
            ForEach(Array(buddies.prefix(maxVisible))) { buddy in
                BuddyAvatarCircle(buddy: buddy, size: size)
            }
            if buddies.count > maxVisible {
                ZStack {
                    Circle()
                        .fill(WCTheme.subtlePill)
                    Text("+\(buddies.count - maxVisible)")
                        .font(.system(size: size * 0.38, weight: .black, design: .rounded))
                        .foregroundStyle(WCTheme.obsidian)
                }
                .frame(width: size, height: size)
                .overlay(Circle().strokeBorder(Color.white, lineWidth: 2))
            }
        }
    }
}

// MARK: - Join Friend's Shared Trip Sheet (`Invite Code` or `Invite Link`)

struct JoinSharedTripSheet: View {
    @Environment(TravelStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var codeOrLinkInput: String = ""
    @State private var yourDisplayName: String = ""
    @State private var isJoining: Bool = false
    @State private var errorMessage: String? = nil

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Join a Friend's Trip")
                            .font(.system(size: 22, weight: .heavy, design: .rounded))
                            .foregroundStyle(WCTheme.obsidian)
                        Text("Enter their Invite Code (e.g. WC-8K4P9M) or paste the full WhatsApp / AirDrop invite message to co-edit routes & split expenses together.")
                            .font(.system(size: 13))
                            .foregroundStyle(WCTheme.secondaryInk)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("Invite Code or Link", systemImage: "key.fill")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(WCTheme.obsidian)
                            Spacer()
                            Button {
                                if let clip = UIPasteboard.general.string {
                                    codeOrLinkInput = clip
                                }
                            } label: {
                                Label("Paste", systemImage: "doc.on.clipboard")
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(WCTheme.subtlePill, in: Capsule())
                                    .foregroundStyle(WCTheme.obsidian)
                            }
                            .buttonStyle(.plain)
                        }

                        TextField("e.g. WC-8K4P9M or wandercraft://join?...", text: $codeOrLinkInput, axis: .vertical)
                            .font(.system(size: 14, weight: .semibold, design: .monospaced))
                            .lineLimit(1...4)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(12)
                            .background(WCTheme.subtlePill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                        Label("Your Name on the Trip", systemImage: "person.fill")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(WCTheme.obsidian)
                            .padding(.top, 4)

                        TextField("Your name (e.g. Alex)", text: $yourDisplayName)
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .padding(12)
                            .background(WCTheme.subtlePill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .padding(18)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .shadow(color: .black.opacity(0.05), radius: 12, y: 5)

                    if let errorMessage {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Text(errorMessage)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(WCTheme.obsidian)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    Button {
                        performJoin()
                    } label: {
                        HStack(spacing: 8) {
                            if isJoining {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: "person.2.badge.plus.fill")
                            }
                            Text(isJoining ? "Joining Shared Trip..." : "Join & Open Shared Trip")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(WCTheme.obsidian, in: Capsule())
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.14), radius: 12, y: 5)
                    }
                    .buttonStyle(.plain)
                    .disabled(isJoining || codeOrLinkInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(18)
            }
            .background(WCTheme.canvas.ignoresSafeArea())
            .navigationTitle("Join Shared Trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear {
                if yourDisplayName.isEmpty {
                    yourDisplayName = store.currentUser?.name ?? ""
                }
            }
        }
    }

    private func performJoin() {
        errorMessage = nil
        isJoining = true
        Task {
            defer { isJoining = false }
            do {
                _ = try await store.joinSharedTrip(
                    rawInput: codeOrLinkInput,
                    customJoinerName: yourDisplayName
                )
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

// MARK: - Main Trip Friends, Live Co-Editing Invite & Split Expenses Sheet

struct TripFriendsAndSplitSheet: View {
    @Environment(TravelStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let tripID: UUID
    @State var activeSection: FriendsSheetSection = .buddies

    // Add Buddy form state
    @State private var newFriendName: String = ""
    @State private var newFriendEmail: String = ""
    @State private var selectedColorHex: String = "sky"
    @State private var showQRCode: Bool = false
    @State private var isSyncingNow: Bool = false

    // Add Expense form state
    @State private var showAddExpenseForm: Bool = false
    @State private var expTitle: String = ""
    @State private var expAmountText: String = ""
    @State private var expCategory: ExpenseCategory = .food
    @State private var expPaidByID: UUID = UUID()
    @State private var expSplitIDs: Set<UUID> = []
    @State private var expDay: Int = 0 // 0 = Any Day

    private let colorChoices: [(hex: String, color: Color)] = [
        ("sky", Color(red: 0.11, green: 0.62, blue: 0.96)),
        ("mint", Color(red: 0.16, green: 0.72, blue: 0.46)),
        ("coral", Color(red: 0.93, green: 0.39, blue: 0.42)),
        ("lavender", Color(red: 0.56, green: 0.42, blue: 0.92)),
        ("amber", Color(red: 0.92, green: 0.56, blue: 0.14))
    ]
    private let currencies = ["$", "HK$", "¥", "₫", "NT$", "€"]

    private var trip: Trip? {
        store.trips.first { $0.id == tripID }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let trip {
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 18) {
                            segmentedHeader

                            if activeSection == .buddies {
                                liveInviteAndQRCard(trip: trip)
                                buddiesListCard(trip: trip)
                                addFriendCard(trip: trip)
                            } else {
                                budgetAndPerPersonCard(trip: trip)
                                settlementCard(trip: trip)
                                addOrListExpensesSection(trip: trip)
                            }
                        }
                        .padding(18)
                        .padding(.bottom, 32)
                    }
                    .background(WCTheme.canvas.ignoresSafeArea())
                } else {
                    ContentUnavailableView("Trip Unavailable", systemImage: "exclamationmark.triangle")
                }
            }
            .navigationTitle(activeSection == .buddies ? "Trip Friends & Invite" : "Split & Per-Person Budget")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(WCTheme.obsidian)
                }
            }
            .task {
                _ = await store.prepareTripForSharing(tripID)
                initializeDefaultExpensePayer()
            }
        }
    }

    private var segmentedHeader: some View {
        HStack(spacing: 4) {
            ForEach(FriendsSheetSection.allCases) { sec in
                let active = activeSection == sec
                Button {
                    withAnimation(.snappy) {
                        activeSection = sec
                        initializeDefaultExpensePayer()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: sec == .buddies ? "person.2.fill" : "dollarsign.arrow.circlepath")
                            .font(.system(size: 12, weight: .bold))
                        Text(sec.rawValue)
                            .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(active ? WCTheme.obsidian : Color.clear, in: Capsule())
                    .foregroundStyle(active ? .white : WCTheme.secondaryInk)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Color.white, in: Capsule())
        .shadow(color: .black.opacity(0.05), radius: 8, y: 3)
    }

    // MARK: - Section 1A: Invite Code, WhatsApp ShareLink & QR Code

    private func liveInviteAndQRCard(trip: Trip) -> some View {
        let code = TripCloudSyncService.shared.displayInviteCode(from: trip.inviteCode ?? "WC-READY")
        let shareMessage = TripCloudSyncService.shared.makeShareInviteMessage(
            for: trip,
            inviterName: store.activeActorDisplayName
        )

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(WCTheme.mintSticker)
                            .frame(width: 8, height: 8)
                        Text("CO-EDITING INVITE")
                            .font(.system(size: 11, weight: .black, design: .rounded))
                            .tracking(0.6)
                            .foregroundStyle(WCTheme.secondaryInk)
                    }
                    Text("Invite Friends to Edit Together")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(WCTheme.obsidian)
                }

                Spacer()

                Button {
                    Task {
                        isSyncingNow = true
                        await store.syncSharedTripNow(trip.id, silent: false)
                        isSyncingNow = false
                    }
                } label: {
                    HStack(spacing: 4) {
                        if isSyncingNow {
                            ProgressView().scaleEffect(0.7)
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 11.5, weight: .bold))
                        }
                        Text("Sync")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    }
                    .padding(.horizontal, 11)
                    .frame(height: 30)
                    .background(WCTheme.subtlePill, in: Capsule())
                    .foregroundStyle(WCTheme.obsidian)
                }
                .buttonStyle(.plain)
            }

            // Big Invite Code Pill + 1-Tap Copy
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Trip Invite Code")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(WCTheme.secondaryInk)
                    Text(code)
                        .font(.system(size: 22, weight: .black, design: .monospaced))
                        .foregroundStyle(WCTheme.obsidian)
                }

                Spacer()

                Button {
                    UIPasteboard.general.string = code
                    store.showToast("Copied Invite Code \(code)!")
                } label: {
                    Label("Copy Code", systemImage: "doc.on.doc.fill")
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .padding(.horizontal, 13)
                        .frame(height: 36)
                        .background(Color.white, in: Capsule())
                        .foregroundStyle(WCTheme.obsidian)
                        .shadow(color: .black.opacity(0.06), radius: 5, y: 2)
                }
                .buttonStyle(.plain)
            }
            .padding(14)
            .background(WCTheme.subtlePill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            // Primary Share via WhatsApp / AirDrop / Messages + QR Toggle
            HStack(spacing: 10) {
                ShareLink(item: shareMessage) {
                    HStack(spacing: 7) {
                        Image(systemName: "square.and.arrow.up.fill")
                        Text("Share Invite Link")
                    }
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(WCTheme.obsidian, in: Capsule())
                    .foregroundStyle(.white)
                }
                .buttonStyle(.plain)

                Button {
                    withAnimation(.snappy) { showQRCode.toggle() }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "qrcode")
                        Text(showQRCode ? "Hide QR" : "QR Code")
                    }
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .padding(.horizontal, 16)
                    .frame(height: 46)
                    .background(WCTheme.subtlePill, in: Capsule())
                    .foregroundStyle(WCTheme.obsidian)
                }
                .buttonStyle(.plain)
            }

            if showQRCode {
                let qrPayload = TripCloudSyncService.shared.makeCompactQRJoinString(for: trip)
                if let qrImg = TripCloudSyncService.shared.generateQRCodeImage(from: qrPayload) {
                    VStack(spacing: 8) {
                        Image(uiImage: qrImg)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 185, height: 185)
                            .padding(12)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(Color.black.opacity(0.08), lineWidth: 1)
                            )

                        Text("Scan with iPhone Camera to open & join \"\(trip.title)\"")
                            .font(.caption)
                            .foregroundStyle(WCTheme.secondaryInk)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
                }
            }
        }
        .padding(18)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 14, y: 6)
    }

    // MARK: - Section 1B: Travel Buddies Roster

    private func buddiesListCard(trip: Trip) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Travel Buddies (\(trip.buddies.count))")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(WCTheme.obsidian)
                Spacer()
                Text("\(trip.currencySymbol)\(Int(round(trip.perPersonEstimatedBudget))) est./person")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(WCTheme.subtlePill, in: Capsule())
                    .foregroundStyle(WCTheme.obsidian)
            }

            ForEach(trip.buddies) { buddy in
                let net = trip.netBalance(for: buddy.id)
                HStack(spacing: 12) {
                    BuddyAvatarCircle(buddy: buddy, size: 40)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(buddy.name)
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(WCTheme.obsidian)
                            if buddy.isOwner {
                                Text("Organizer")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(WCTheme.mintSticker.opacity(0.30), in: Capsule())
                                    .foregroundStyle(WCTheme.obsidian)
                            }
                        }
                        if !buddy.email.isEmpty {
                            Text(buddy.email)
                                .font(.caption)
                                .foregroundStyle(WCTheme.secondaryInk)
                        }
                    }

                    Spacer()

                    if !trip.expenses.isEmpty && abs(net) >= 0.05 {
                        Text(net > 0
                             ? "+\(trip.currencySymbol)\(String(format: "%.0f", net))"
                             : "-\(trip.currencySymbol)\(String(format: "%.0f", abs(net)))")
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background((net > 0 ? Color.green : Color.orange).opacity(0.14), in: Capsule())
                            .foregroundStyle(net > 0 ? Color(red: 0.10, green: 0.55, blue: 0.28) : Color(red: 0.82, green: 0.36, blue: 0.08))
                    }

                    if !buddy.isOwner {
                        Button {
                            store.removeBuddy(from: trip.id, buddyID: buddy.id)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary.opacity(0.6))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .padding(18)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 12, y: 5)
    }

    private func addFriendCard(trip: Trip) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Add a Travel Buddy Manually", systemImage: "person.badge.plus")
                .font(.system(size: 14.5, weight: .bold, design: .rounded))
                .foregroundStyle(WCTheme.obsidian)

            TextField("Friend's Name (e.g. Emily, Jason)", text: $newFriendName)
                .font(.system(size: 14.5, weight: .semibold, design: .rounded))
                .padding(.horizontal, 13)
                .frame(height: 42)
                .background(WCTheme.subtlePill, in: RoundedRectangle(cornerRadius: 13, style: .continuous))

            HStack(spacing: 10) {
                TextField("Email (optional)", text: $newFriendEmail)
                    .font(.system(size: 13.5))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(.horizontal, 13)
                    .frame(height: 40)
                    .background(WCTheme.subtlePill, in: RoundedRectangle(cornerRadius: 13, style: .continuous))

                HStack(spacing: 6) {
                    ForEach(colorChoices, id: \.hex) { item in
                        Button {
                            selectedColorHex = item.hex
                        } label: {
                            Circle()
                                .fill(item.color)
                                .frame(width: 24, height: 24)
                                .overlay(
                                    Circle()
                                        .strokeBorder(WCTheme.obsidian, lineWidth: selectedColorHex == item.hex ? 2.5 : 0)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Button {
                store.addBuddy(
                    to: trip.id,
                    name: newFriendName,
                    email: newFriendEmail,
                    colorHex: selectedColorHex
                )
                newFriendName = ""
                newFriendEmail = ""
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .black))
                    Text("Add Friend to Trip")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(WCTheme.obsidian, in: Capsule())
                .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .disabled(newFriendName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(18)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 12, y: 5)
    }

    // MARK: - Section 2A: Per-Person Budget & Split Overview

    private func budgetAndPerPersonCard(trip: Trip) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Per-Person & Group Budget")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(WCTheme.obsidian)
                Spacer()
                Menu {
                    ForEach(currencies, id: \.self) { cur in
                        Button(cur) {
                            store.updateTripCurrency(in: trip.id, symbol: cur)
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text("Currency: \(trip.currencySymbol)")
                            .font(.caption.weight(.bold))
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 9, weight: .bold))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(WCTheme.subtlePill, in: Capsule())
                    .foregroundStyle(WCTheme.obsidian)
                }
            }

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("ACTUAL LOGGED")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundStyle(WCTheme.secondaryInk)
                    Text("\(trip.currencySymbol)\(String(format: "%.0f", trip.perPersonLoggedExpense)) / person")
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundStyle(WCTheme.obsidian)
                    Text("Group total: \(trip.currencySymbol)\(String(format: "%.0f", trip.totalLoggedExpenses))")
                        .font(.caption)
                        .foregroundStyle(WCTheme.secondaryInk)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(WCTheme.mintSticker.opacity(0.20), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text("ITINERARY ESTIMATE")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundStyle(WCTheme.secondaryInk)
                    Text("~\(trip.currencySymbol)\(String(format: "%.0f", trip.perPersonEstimatedBudget)) / person")
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundStyle(WCTheme.obsidian)
                    Text("Stops est.: ~\(trip.currencySymbol)\(String(format: "%.0f", trip.totalEstimatedBudget))")
                        .font(.caption)
                        .foregroundStyle(WCTheme.secondaryInk)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(WCTheme.subtlePill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }

            if trip.expenses.isEmpty && !trip.stops.isEmpty {
                Button {
                    store.importEstimatedStopsAsExpenses(in: trip.id)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "wand.and.stars")
                        Text("1-Tap Import Stop Estimates as Shared Expenses")
                    }
                    .font(.caption.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
                    .background(WCTheme.subtlePill, in: Capsule())
                    .foregroundStyle(WCTheme.obsidian)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 12, y: 5)
    }

    // MARK: - Section 2B: Smart Splitwise Settlement ("Who Owes Whom")

    private func settlementCard(trip: Trip) -> some View {
        let transfers = trip.calculateSettlements()

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Who Owes Whom (Auto-Split)", systemImage: "arrow.left.arrow.right.circle.fill")
                    .font(.system(size: 15.5, weight: .bold, design: .rounded))
                    .foregroundStyle(WCTheme.obsidian)
                Spacer()
                if !transfers.isEmpty {
                    Button {
                        let lines = transfers.map {
                            "• \($0.fromBuddy.name) → \($0.toBuddy.name): \(trip.currencySymbol)\(String(format: "%.2f", $0.amount))"
                        }.joined(separator: "\n")
                        let summary = "🧾 \(trip.title) Split Summary:\n\(lines)"
                        UIPasteboard.general.string = summary
                        store.showToast("Copied Split Summary for WhatsApp!")
                    } label: {
                        Label("Copy", systemImage: "doc.on.doc")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(WCTheme.subtlePill, in: Capsule())
                            .foregroundStyle(WCTheme.obsidian)
                    }
                    .buttonStyle(.plain)
                }
            }

            if trip.buddies.count < 2 {
                Text("Add at least 1 friend in 'Buddies & Invite' to automatically calculate who owes whom.")
                    .font(.caption)
                    .foregroundStyle(WCTheme.secondaryInk)
            } else if transfers.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text(trip.expenses.isEmpty
                         ? "Log an expense below and WanderCraft will compute the exact split!"
                         : "Everyone is 100% settled up!")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(WCTheme.secondaryInk)
                }
            } else {
                ForEach(transfers) { item in
                    HStack(spacing: 10) {
                        BuddyAvatarCircle(buddy: item.fromBuddy, size: 30)
                        Text(item.fromBuddy.name)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                        Image(systemName: "arrow.right")
                            .font(.caption.weight(.black))
                            .foregroundStyle(WCTheme.secondaryInk)
                        BuddyAvatarCircle(buddy: item.toBuddy, size: 30)
                        Text(item.toBuddy.name)
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                        Spacer()
                        Text("\(trip.currencySymbol)\(String(format: "%.2f", item.amount))")
                            .font(.system(size: 15, weight: .heavy, design: .monospaced))
                            .foregroundStyle(WCTheme.obsidian)
                    }
                    .padding(11)
                    .background(WCTheme.subtlePill.opacity(0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
        .padding(18)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 12, y: 5)
    }

    // MARK: - Section 2C: Add & List Shared Expenses

    private func addOrListExpensesSection(trip: Trip) -> some View {
        let buddyMap = Dictionary(uniqueKeysWithValues: trip.buddies.map { ($0.id, $0) })

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Shared Expenses (\(trip.expenses.count))")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(WCTheme.obsidian)
                Spacer()
                Button {
                    initializeDefaultExpensePayer()
                    withAnimation(.snappy) { showAddExpenseForm.toggle() }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: showAddExpenseForm ? "xmark" : "plus")
                            .font(.system(size: 11, weight: .black))
                        Text(showAddExpenseForm ? "Close" : "Add Expense")
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    }
                    .padding(.horizontal, 13)
                    .frame(height: 34)
                    .background(WCTheme.obsidian, in: Capsule())
                    .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }

            if showAddExpenseForm {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        TextField("What was it? (e.g. Seafood Dinner, Grab Taxi)", text: $expTitle)
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .padding(.horizontal, 12)
                            .frame(height: 42)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 12))

                        HStack(spacing: 4) {
                            Text(trip.currencySymbol)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(WCTheme.secondaryInk)
                            TextField("0", text: $expAmountText)
                                .font(.system(size: 15, weight: .heavy, design: .monospaced))
                                .keyboardType(.decimalPad)
                                .frame(width: 72)
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 42)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 12))
                    }

                    // Category chips
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(ExpenseCategory.allCases) { cat in
                                let sel = expCategory == cat
                                Button {
                                    expCategory = cat
                                } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: cat.icon)
                                        Text(cat.rawValue)
                                    }
                                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                    .padding(.horizontal, 10)
                                    .frame(height: 30)
                                    .background(sel ? WCTheme.obsidian : Color.white, in: Capsule())
                                    .foregroundStyle(sel ? .white : WCTheme.obsidian)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    // Paid By picker
                    HStack {
                        Text("Paid by:")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(WCTheme.secondaryInk)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(trip.buddies) { buddy in
                                    let active = expPaidByID == buddy.id
                                    Button {
                                        expPaidByID = buddy.id
                                    } label: {
                                        HStack(spacing: 5) {
                                            BuddyAvatarCircle(buddy: buddy, size: 20)
                                            Text(buddy.name)
                                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                        }
                                        .padding(.horizontal, 9)
                                        .frame(height: 29)
                                        .background(active ? WCTheme.obsidian : Color.white, in: Capsule())
                                        .foregroundStyle(active ? .white : WCTheme.obsidian)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    // Split Between multi-select chips
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Split equally among (\(expSplitIDs.count)):")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(WCTheme.secondaryInk)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(trip.buddies) { buddy in
                                    let included = expSplitIDs.contains(buddy.id)
                                    Button {
                                        if included && expSplitIDs.count > 1 {
                                            expSplitIDs.remove(buddy.id)
                                        } else {
                                            expSplitIDs.insert(buddy.id)
                                        }
                                    } label: {
                                        HStack(spacing: 4) {
                                            Image(systemName: included ? "checkmark.circle.fill" : "circle")
                                                .font(.system(size: 11, weight: .bold))
                                                .foregroundStyle(included ? .green : .secondary)
                                            Text(buddy.name)
                                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                        }
                                        .padding(.horizontal, 9)
                                        .frame(height: 28)
                                        .background(Color.white, in: Capsule())
                                        .foregroundStyle(WCTheme.obsidian)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    Button {
                        saveNewExpense(trip: trip)
                    } label: {
                        Text("Save Shared Expense")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .background(WCTheme.obsidian, in: Capsule())
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                    .disabled((Double(expAmountText) ?? 0) <= 0)
                }
                .padding(14)
                .background(WCTheme.subtlePill, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }

            if trip.expenses.isEmpty {
                Text("No shared expenses logged yet. Tap '+ Add Expense' whenever someone pays for meals, taxis, or tickets!")
                    .font(.caption)
                    .foregroundStyle(WCTheme.secondaryInk)
                    .padding(.vertical, 6)
            } else {
                ForEach(trip.expenses) { exp in
                    let payerName = buddyMap[exp.paidByBuddyID]?.name ?? "Buddy"
                    let splitCount = max(1, exp.participantBuddyIDs.count)
                    HStack(spacing: 12) {
                        Image(systemName: exp.category.icon)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(exp.category.tint)
                            .frame(width: 36, height: 36)
                            .background(exp.category.tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 11, style: .continuous))

                        VStack(alignment: .leading, spacing: 2) {
                            Text(exp.title)
                                .font(.system(size: 14.5, weight: .bold, design: .rounded))
                                .foregroundStyle(WCTheme.obsidian)
                            Text("Paid by **\(payerName)** · Split \(splitCount) ways (\(trip.currencySymbol)\(String(format: "%.1f", exp.amount / Double(splitCount)))/ea)")
                                .font(.system(size: 11.5))
                                .foregroundStyle(WCTheme.secondaryInk)
                        }

                        Spacer()

                        Text("\(trip.currencySymbol)\(String(format: "%.0f", exp.amount))")
                            .font(.system(size: 15, weight: .heavy, design: .monospaced))
                            .foregroundStyle(WCTheme.obsidian)

                        Button {
                            store.deleteExpense(in: trip.id, expenseID: exp.id)
                        } label: {
                            Image(systemName: "trash")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, 5)
                }
            }
        }
        .padding(18)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 12, y: 5)
    }

    private func initializeDefaultExpensePayer() {
        store.ensureOwnerBuddy(in: tripID)
        guard let trip = store.trips.first(where: { $0.id == tripID }) else { return }
        if !trip.buddies.contains(where: { $0.id == expPaidByID }),
           let first = trip.buddies.first {
            expPaidByID = first.id
        }
        if expSplitIDs.isEmpty {
            expSplitIDs = Set(trip.buddies.map(\.id))
        }
    }

    private func saveNewExpense(trip: Trip) {
        guard let amount = Double(expAmountText), amount > 0 else { return }
        let payer = trip.buddies.contains(where: { $0.id == expPaidByID })
            ? expPaidByID
            : (trip.buddies.first?.id ?? UUID())
        let splitList = expSplitIDs.isEmpty ? trip.buddies.map(\.id) : Array(expSplitIDs)
        store.addExpense(
            to: trip.id,
            title: expTitle,
            amount: amount,
            category: expCategory,
            paidByBuddyID: payer,
            participantBuddyIDs: splitList,
            dayNumber: expDay > 0 ? expDay : nil
        )
        expTitle = ""
        expAmountText = ""
        withAnimation(.snappy) { showAddExpenseForm = false }
    }
}
