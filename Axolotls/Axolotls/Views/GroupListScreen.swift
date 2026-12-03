//
//  GroupListScreen.swift
//  Axolotls
//
//  Full-page, searchable list of the user's groups. Used for both
//  "See All" (current groups) and the Archive (groups that ended 3+ days ago).
//

import SwiftUI

struct GroupListScreen: View {
    enum Kind {
        case current
        case archived

        var title: String {
            switch self {
            case .current: "Groups"
            case .archived: "Archive"
            }
        }
    }

    let kind: Kind

    @EnvironmentObject private var session: AppSession
    @State private var viewModel = GroupsViewModel()
    @State private var leaveViewModel = GroupDetailsViewModel()
    @State private var searchText = ""
    @State private var groupToLeave: Group?
    @State private var reloadID = 0
    @State private var needsReloadOnReturn = false

    private var allGroups: [Group] {
        kind == .current ? viewModel.currentGroups : viewModel.archivedGroups
    }

    private var visibleGroups: [Group] {
        Group.filter(allGroups, matching: searchText)
    }

    var body: some View {
        let darkPurple = Color(red: 0.2196, green: 0.1568, blue: 0.3058)
        let mediumPurple = Color(red: 0.4117, green: 0.2941, blue: 0.5764)

        ZStack {
            LinearGradient(
                gradient: Gradient(colors: [darkPurple, mediumPurple]),
                startPoint: .trailing,
                endPoint: .bottomLeading
            )
            .ignoresSafeArea()

            content
        }
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .searchable(text: $searchText, prompt: "Search by name")
        .onAppear {
            if needsReloadOnReturn {
                needsReloadOnReturn = false
                reloadID += 1
            }
        }
        .onDisappear { needsReloadOnReturn = true }
        .task(id: "\(session.userID ?? "")-\(reloadID)") {
            await viewModel.loadGroups(for: session.userID)
        }
        .confirmationDialog(
            "Remove yourself from \(groupToLeave?.name ?? "this group")?",
            isPresented: Binding(
                get: { groupToLeave != nil },
                set: { if !$0 { groupToLeave = nil } }
            ),
            titleVisibility: .visible,
            presenting: groupToLeave
        ) { group in
            Button("Leave Group", role: .destructive) {
                Task {
                    if await leaveViewModel.leaveGroup(groupId: group.id, userId: session.userID) {
                        reloadID += 1
                    }
                }
            }
            Button("Cancel", role: .cancel) { }
        } message: { _ in
            Text("You will lose access to this group's photos. You cannot undo this action.")
        }
        .alert(
            "Couldn't leave the group",
            isPresented: Binding(
                get: { leaveViewModel.leaveErrorMessage != nil },
                set: { if !$0 { leaveViewModel.leaveErrorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(leaveViewModel.leaveErrorMessage ?? "")
        }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading {
            ProgressView("Loading groups...")
        } else if let errorMessage = viewModel.errorMessage {
            ContentUnavailableView(
                "Unable to Load Groups",
                systemImage: "exclamationmark.triangle",
                description: Text(errorMessage)
            )
        } else if allGroups.isEmpty {
            switch kind {
            case .current:
                ContentUnavailableView(
                    "No Current Groups",
                    systemImage: "person.3",
                    description: Text("Groups you join will appear here.")
                )
            case .archived:
                ContentUnavailableView(
                    "Archive Is Empty",
                    systemImage: "archivebox",
                    description: Text("Groups move here 3 days after their event ends.")
                )
            }
        } else if visibleGroups.isEmpty {
            ContentUnavailableView.search(text: searchText)
        } else {
            List(visibleGroups) { group in
                NavigationLink {
                    GroupDetailsView(group: group)
                } label: {
                    GroupRow(group: group, showsEndDate: kind == .archived)
                }
                .swipeActions(edge: .trailing) {
                    if kind == .archived {
                        Button("Leave", systemImage: "rectangle.portrait.and.arrow.right") {
                            groupToLeave = group
                        }
                        .tint(.red)
                    }
                }
                .contextMenu {
                    if kind == .archived {
                        Button("Leave Group", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                            groupToLeave = group
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
    }
}

/// One group in a list: name, description, and (for archived groups) when it ended.
struct GroupRow: View {
    let group: Group
    var showsEndDate = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(group.name)
                .font(.headline)
            if !group.description.isEmpty {
                Text(group.description)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            if showsEndDate {
                Text("Ended \(group.revealAt.formatted(date: .abbreviated, time: .omitted))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
