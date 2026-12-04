//
//  FriendsView.swift
//  Axolotls
//
//  Created by Stephanie Reed on 12/3/26.
//

import SwiftUI

struct FriendsView: View {
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            FriendsListView()
                .tabItem {
                    Label("Friends", systemImage: "person.2.fill")
                }
                .tag(0)

            AddFriendsView()
                .tabItem {
                    Label("Add Friends", systemImage: "person.badge.plus")
                }
                .tag(1)
        }
        .tint(PhotosTheme.coral)
        .toolbarBackground(.hidden, for: .tabBar)
        .toolbarColorScheme(.dark, for: .tabBar)
        .navigationTitle("Friends")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
    }
}
