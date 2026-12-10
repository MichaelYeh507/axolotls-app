import SwiftUI

struct InviteDetailsPopup: View {
    let group: Group
    let onResponded: () async -> Void

    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss
    @State private var invitesViewModel = InvitesViewModel()
    @State private var groupDetailsViewModel = GroupDetailsViewModel()

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                if !invitesViewModel.isLoading, let inviter = invitesViewModel.inviter {
                    ScrollView {
                        VStack(spacing: 16) {
                            HStack {
                                Spacer()
                                Button {
                                    dismiss()
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.title2)
                                        .foregroundStyle(.white.opacity(0.75))
                                }
                                .accessibilityLabel("Close invitation details")
                            }

                            Image(systemName: "envelope.badge.fill")
                                .font(.system(size: 42))
                                .foregroundStyle(PhotosTheme.coral)

                            VStack(spacing: 8) {
                                Text("\(displayName(for: inviter)) invited you to join: \(group.name)")
                                    .font(.title.bold())
                                    .multilineTextAlignment(.center)
                                Text(group.description)
                                    .font(.body)
                                    .foregroundStyle(.white.opacity(0.8))
                                    .multilineTextAlignment(.center)
                                Label(
                                    "Reveals \(group.revealAt.formatted(date: .abbreviated, time: .shortened))",
                                    systemImage: "clock"
                                )
                                .font(.subheadline)
                                .foregroundStyle(.white.opacity(0.8))
                                .multilineTextAlignment(.center)
                            }

                            VStack(alignment: .leading, spacing: 10) {
                                Text("Members")
                                    .font(.headline)

                                if groupDetailsViewModel.isLoading {
                                    ProgressView("Loading members...")
                                        .tint(.white)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                } else if let errorMessage = groupDetailsViewModel.errorMessage {
                                    Text(errorMessage)
                                        .font(.subheadline)
                                        .foregroundStyle(.white.opacity(0.8))
                                } else if groupDetailsViewModel.members.isEmpty {
                                    Text("No active members yet.")
                                        .font(.subheadline)
                                        .foregroundStyle(.white.opacity(0.8))
                                } else {
                                    ForEach(groupDetailsViewModel.members) { member in
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(member.displayName)
                                                .font(.subheadline.weight(.medium))
                                            Text("@\(member.username)")
                                                .font(.caption)
                                                .foregroundStyle(.white.opacity(0.7))
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .frame(maxHeight: 400)
                } else {
                    ProgressView("Loading invite details...")
                        .tint(.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                if let errorMessage = invitesViewModel.errorMessage {
                    Text(errorMessage)
                        .font(.subheadline)
                        .foregroundStyle(.red.opacity(0.9))
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: 10) {
                    Button(action: acceptInvite) {
                        actionLabel("Accept Invitation")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(PhotosTheme.coral)
                    .foregroundStyle(.black)

                    Button(action: declineInvite) {
                        actionLabel("Decline Invitation")
                    }
                    .buttonStyle(.bordered)
                    .tint(.white)
                }
                .disabled(invitesViewModel.isSaving)
            }
            .foregroundStyle(.white)
            .padding(24)
            .frame(maxWidth: 450)
            .background(
                LinearGradient(
                    colors: [PhotosTheme.mediumPurple, PhotosTheme.darkPurple],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                in: RoundedRectangle(cornerRadius: 28)
            )
            .shadow(radius: 20)
            .padding(.horizontal, 28)
        }
        .task(id: "\(group.id ?? "")-\(session.userID ?? "")") {
            await invitesViewModel.findInviter(
                groupId: group.id,
                curUserId: session.userID
            )
            await groupDetailsViewModel.loadMembers(
                groupId: group.id,
                curUserId: session.userID
            )
        }
        .transition(.opacity.combined(with: .scale(scale: 0.9)))
        .accessibilityAddTraits(.isModal)
    }

    private func displayName(for inviter: UserProfile) -> String {
        let displayName = inviter.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return displayName.isEmpty ? inviter.username : displayName
    }

    private func actionLabel(_ title: String) -> some View {
        HStack {
            if invitesViewModel.isSaving {
                ProgressView()
                    .tint(.black)
            }
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
    }

    private func acceptInvite() {
        Task {
            guard await invitesViewModel.acceptInvite(
                userId: session.userID,
                groupId: group.id
            ) else {
                return
            }
            await onResponded()
            dismiss()
        }
    }

    private func declineInvite() {
        Task {
            guard await invitesViewModel.declineInvite(
                userId: session.userID,
                groupId: group.id
            ) else {
                return
            }
            await onResponded()
            dismiss()
        }
    }
}
