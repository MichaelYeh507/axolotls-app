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

    private let memoryOrange = Color(red: 0.9921, green: 0.5882, blue: 0.5098) // theme coral, same as the home buttons

    /// Archived groups whose anniversary is today (search applied).
    private var visibleMemories: [Group] {
        Group.onThisDay(visibleGroups)
    }

    /// Everything else, so a memory isn't listed twice.
    private var visibleOthers: [Group] {
        let memoryIDs = Set(visibleMemories.compactMap(\.id))
        return visibleGroups.filter { !memoryIDs.contains($0.id ?? "") }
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
            List {
                if kind == .archived && !visibleMemories.isEmpty {
                    Section {
                        ForEach(visibleMemories) { group in
                            row(for: group)
                        }
                    } header: {
                        Label("On This Day", systemImage: "clock.fill")
                            .font(.headline)
                            .foregroundStyle(memoryOrange)
                            .textCase(nil)
                    }
                    .listRowBackground(memoryOrange)
                    .foregroundStyle(.black)

                    Section {
                        ForEach(visibleOthers) { group in
                            row(for: group)
                        }
                    } header: {
                        Text("All Archived")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .textCase(nil)
                    }
                } else {
                    ForEach(visibleGroups) { group in
                        row(for: group)
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
    }
}

extension GroupListScreen {
    @ViewBuilder
    fileprivate func row(for group: Group) -> some View {
        NavigationLink {
            GroupDetailsView(group: group)
        } label: {
            GroupRow(
                group: group,
                showsEndDate: kind == .archived,
                yearsAgo: kind == .archived ? group.yearsAgoToday() : nil
            )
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
}

/// One group in a list: name, description, and (for archived groups) when it ended.
struct GroupRow: View {
    let group: Group
    var showsEndDate = false
    /// Set when today is this group's anniversary; shows a "1 year ago" tag.
    var yearsAgo: Int? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(group.name)
                    .font(.headline)
                if let yearsAgo {
                    Text(Group.yearsAgoText(yearsAgo))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(.white, in: Capsule())
                }
            }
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
