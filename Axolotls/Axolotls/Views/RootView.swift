import SwiftUI
import Combine

private enum HomeNavigationRoute: Hashable {
    case newGroup
    case createdGroupDetails(Group)

    static func == (lhs: HomeNavigationRoute, rhs: HomeNavigationRoute) -> Bool {
        switch (lhs, rhs) {
        case (.newGroup, .newGroup):
            true
        case let (.createdGroupDetails(lhsGroup), .createdGroupDetails(rhsGroup)):
            (lhsGroup.id ?? lhsGroup.joinCode) == (rhsGroup.id ?? rhsGroup.joinCode)
        default:
            false
        }
    }

    func hash(into hasher: inout Hasher) {
        switch self {
        case .newGroup:
            hasher.combine(0)
        case .createdGroupDetails(let group):
            hasher.combine(1)
            hasher.combine(group.id ?? group.joinCode)
        }
    }
}

/// Switches the whole app between logged-out and logged-in.
struct RootView: View {
    @EnvironmentObject var session: AppSession
    @State private var viewModel = RootViewModel()
    @State private var friendsViewModel = AddFriendsViewModel()
    @State private var groupsRefreshID = 0
    @State private var memoriesToday = 0
    @State private var navigationPath: [HomeNavigationRoute] = []

    var body: some View {
        ZStack {
            ScreenBackground()

            switch session.state {
            case .loading:
                ProgressView()
            case .signedOut:
                SignedOutFlowView()
            case .signedIn:
                NavigationStack(path: $navigationPath) {
                    ZStack {
                        ScreenBackground()

                        VStack(spacing: 12) {
                            Text(session.profile.map { "Hi, \($0.displayName)!" } ?? "Hi!")
                                .font(.title2.bold())
                                .foregroundStyle(.white)
                            if (!viewModel.pending.isEmpty) {
                                InvitesView(
                                    pendingGroups: viewModel.pending,
                                    refreshPending: {
                                        await viewModel.loadPending(for: session.userID)
                                        groupsRefreshID += 1
                                    }
                                )
                            }
                            
                            VStack(spacing: 2) {
                                HStack {
                                    Text("Your Groups")
                                        .font(.headline.bold())
                                        .foregroundStyle(.white)
                                    Spacer()
                                    NavigationLink("See All") {
                                        GroupListScreen(kind: .current)
                                    }
                                    .foregroundStyle(AppTheme.coral)
                                }
                                .padding(.horizontal)

                                GroupsView(refreshID: groupsRefreshID) { count in
                                    memoriesToday = count
                                }
                            }

                            // Sized to the button row so the Archive button's edges line up with it
                            VStack(spacing: 12) {
                                NavigationLink {
                                    GroupListScreen(kind: .archived)
                                } label: {
                                    Label("Archive", systemImage: "archivebox")
                                        .font(.title3.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 6)
                                }
                                .buttonStyle(.bordered)
                                .buttonBorderShape(.roundedRectangle)
                                .controlSize(.extraLarge)
                                .tint(.white)
                                .overlay(alignment: .topTrailing) {
                                    // "On This Day" badge: groups that ended on this date in past years
                                    if memoriesToday > 0 {
                                        Label(
                                            memoriesToday == 1 ? "1 memory today" : "\(memoriesToday) memories today",
                                            systemImage: "clock.fill"
                                        )
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.black)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(AppTheme.coral, in: Capsule())
                                        .offset(x: 6, y: -10)
                                        .allowsHitTesting(false)
                                    }
                                }
                                .accessibilityHint(memoriesToday > 0 ? "\(memoriesToday) archived groups ended on this day in past years" : "")

                                HStack {
                                    NavigationLink(value: HomeNavigationRoute.newGroup) {
                                        Text("Create New Group")
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .buttonBorderShape(.roundedRectangle)
                                    .controlSize(.large)
                                    .foregroundStyle(.black)
                                    .tint(AppTheme.coral)
                                
                                    NavigationLink("Join Group by Code") {
                                        JoinGroupView()
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .buttonBorderShape(.roundedRectangle)
                                    .controlSize(.large)
                                    .foregroundStyle(.black)
                                    .tint(AppTheme.coral)
                                }
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            
                            HomeCaptureButton()

                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .task(id: session.userID) {
                            await viewModel.loadPending(for: session.userID)
                            await friendsViewModel.loadPending(for: session.userID)
                        }
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                NavigationLink { SettingsView() } label: { Image(systemName: "person.circle") }
                            }
                            ToolbarItem(placement: .topBarLeading) {
                                NavigationLink { FriendsView() } label: {
                                    Image(systemName: "figure.2.arms.open")
                                        .overlay(alignment: .topTrailing) {
                                            if (!friendsViewModel.isLoadingPending && !friendsViewModel.pendingFriends.isEmpty) {
                                                Circle()
                                                    .fill(.red)
                                                    .frame(width: 10, height: 10)
                                                    .offset(x: 1, y: -3)
                                            }
                                        }
                                }
                            }
                        }
                        .navigationDestination(for: HomeNavigationRoute.self) { route in
                            switch route {
                            case .newGroup:
                                NewGroupView { group in
                                    navigationPath = [.createdGroupDetails(group)]
                                }
                            case .createdGroupDetails(let group):
                                GroupDetailsView(group: group)
                            }
                        }
                    }
                }
                .containerBackground(.clear, for: .navigation)
                .toolbarBackground(.hidden, for: .navigationBar)
            }
        }
    }
    
}
