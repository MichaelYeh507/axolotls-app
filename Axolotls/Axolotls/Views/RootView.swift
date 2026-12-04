import SwiftUI
import Combine
/// Switches the whole app between logged-out and logged-in.
struct RootView: View {
    @EnvironmentObject var session: AppSession
    @State private var viewModel = RootViewModel()
    @State private var friendsViewModel = AddFriendsViewModel()
    @State private var groupsRefreshID = 0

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
                            Text("Hi, \(session.profile?.displayName ?? "")!")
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
                                        GroupsView(refreshID: groupsRefreshID, isFullScreen: true)
                                            .background {
                                                LinearGradient(
                                                    colors: [PhotosTheme.darkPurple, PhotosTheme.mediumPurple],
                                                    startPoint: .trailing,
                                                    endPoint: .bottomLeading
                                                )
                                                .ignoresSafeArea()
                                            }
                                            .navigationTitle("Your Groups")
                                            .navigationBarTitleDisplayMode(.inline)
                                            .toolbarColorScheme(.dark, for: .navigationBar)
                                    }
                                    .foregroundStyle(coral)
                                }
                                .padding(.horizontal)

                                GroupsView(refreshID: groupsRefreshID)
                            }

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
                                                    .frame(width: 14, height: 14)
                                                    .offset(x: 5, y: -8)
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
