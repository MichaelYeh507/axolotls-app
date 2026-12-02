//
//  InvitesView.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/7/26.
//

import SwiftUI

struct InvitesView: View {
    var pendingGroups: [Group]
    var refreshPending: () async -> Void
    
    @State private var selectedGroup: Group?
    
    var body: some View {
        SwiftUI.Group {
            if !pendingGroups.isEmpty {
                List(pendingGroups) { group in
                    Button {
                        selectedGroup = group
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("You were invited to \(group.name)")
                                    .font(.headline)
                            }
                            Spacer()
                            Image(systemName: "info.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(
                        EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 12)
                    )
                }
                .scrollContentBackground(.hidden)
            }
        }
        .frame(height: 100)
        .fullScreenCover(item: $selectedGroup) { group in
            InviteDetailsPopup(group: group) {
                await refreshPending()
            }
            .presentationBackground(.clear)
        }
    }
}
