import SwiftUI
import Combine
/// Switches the whole app between logged-out and logged-in.
struct RootView: View {
    @EnvironmentObject var session: AppSession
    @State private var viewModel = RootViewModel()
    @State private var friendsViewModel = AddFriendsViewModel()
    @State private var groupsRefreshID = 0
    @State private var memoriesToday = 0

    var body: some View {
        let darkPurple = Color(red: 0.2196, green: 0.1568, blue: 0.3058)
        let mediumPurple = Color(red: 0.4117, green: 0.2941, blue: 0.5764)
        let coral = Color(red: 0.9921, green: 0.5882, blue: 0.5098)
        
        ZStack {
            LinearGradient(
                gradient: Gradient(colors: [darkPurple, mediumPurple]),
                startPoint: .trailing,
                endPoint: .bottomLeading
            )
            .ignoresSafeArea()

            switch session.state {
            case .loading:
                ProgressView()
            case .signedOut:
                SignedOutFlowView()
            case .signedIn:
                NavigationStack {
                    ZStack {
                        LinearGradient(
                            gradient: Gradient(colors: [darkPurple, mediumPurple]),
                            startPoint: .trailing,
                            endPoint: .bottomLeading
                        )
                        .ignoresSafeArea()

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
                                    .foregroundStyle(coral)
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
                                        .background(coral, in: Capsule())
                                        .offset(x: 6, y: -10)
                                        .allowsHitTesting(false)
                                    }
                                }
                                .accessibilityHint(memoriesToday > 0 ? "\(memoriesToday) archived groups ended on this day in past years" : "")

                                HStack {
                                    NavigationLink("Create New Group") {
                                        NewGroupView()
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .buttonBorderShape(.roundedRectangle)
                                    .controlSize(.large)
                                    .foregroundStyle(.black)
                                    .tint(coral)
                                
                                    NavigationLink("Join Group by Code") {
                                        JoinGroupView()
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .buttonBorderShape(.roundedRectangle)
                                    .controlSize(.large)
                                    .foregroundStyle(.black)
                                    .tint(coral)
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
                    }
                }
                .containerBackground(.clear, for: .navigation)
                .toolbarBackground(.hidden, for: .navigationBar)
            }
        }
    }
    
}
