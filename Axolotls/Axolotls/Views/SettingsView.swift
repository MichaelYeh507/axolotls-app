import SwiftUI
import Combine

// MARK: - Account Settings

struct SettingsView: View {

    @EnvironmentObject var session: AppSession
    @StateObject private var vm = SettingsViewModel()

    @State private var showDeleteConfirm = false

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
            
            Form {

                // MARK: - Status Messages

                if let error = vm.errorMessage {
                    Section {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }

                if let message = vm.message {
                    Section {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.green)
                    }
                }

                // MARK: - Profile

                Section {

                    TextField("Display name", text: $vm.displayName)

                    TextField("Username", text: $vm.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    Button("Save Profile") {
                        guard let uid = session.userID else {
                            vm.errorMessage = "You must be signed in."
                            return
                        }

                        Task {
                            await vm.saveProfile(
                                uid: uid,
                                profile: session.profile
                            )
                        }
                    }
                    .disabled(
                        !vm.profileChanged(from: session.profile) ||
                        vm.isWorking
                    )
                } header: {
                    Text("Profile").foregroundStyle(.white)
                }

                // MARK: - Notifications
                // Each switch saves as soon as it is flipped (see .onChange(of: vm.prefs) below),
                // so there is no separate "Save Preferences" button.

                Section {

                    Toggle(
                        "Group invites",
                        isOn: $vm.prefs.groupInviteNotificationsEnabled
                    )

                    Toggle(
                        "Photos available",
                        isOn: $vm.prefs.photosAvailableNotificationsEnabled
                    )

                    Toggle(
                        "Quests",
                        isOn: $vm.prefs.questNotificationsEnabled
                    )
                } header: {
                    Text("Notifications").foregroundStyle(.white)
                }

                // MARK: - Account Security

                Section {
                    SecureField(
                        "Current password",
                        text: $vm.currentPassword
                    )
                    .textContentType(.password)

                    Text(
                        "Signed in as \(session.email ?? "")"
                    )
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                    TextField("New email", text: $vm.newEmail)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                        .autocorrectionDisabled()

                    Button("Change Email") {
                        Task {
                            await vm.changeEmail()
                        }
                    }
                    .disabled(
                        vm.newEmail.isEmpty ||
                        vm.currentPassword.isEmpty ||
                        vm.isWorking
                    )

                    SecureField(
                        "New password (6+ characters)",
                        text: $vm.newPassword
                    )
                    .textContentType(.newPassword)

                    Button("Change Password") {
                        Task {
                            await vm.changePassword()
                        }
                    }
                    .disabled(
                        vm.newPassword.count < 6 ||
                        vm.currentPassword.isEmpty ||
                        vm.isWorking
                    )

                } header: {
                    Text("Security").foregroundStyle(.white)
                } footer: {
                    Text(
                        "Changing your email, changing your password, " +
                        "or deleting your account requires your current password."
                    ).foregroundStyle(.gray)
                }

                // MARK: - Account Actions

                Section {

                    Button("Sign Out", role: .destructive) {
                        vm.signOut(session: session)
                    }

                    Button("Delete Account", role: .destructive) {
                        showDeleteConfirm = true
                    }
                } header: {
                    Text("Account").foregroundStyle(.white)
                }

                // MARK: - Loading

                if vm.isWorking {
                    Section {
                        HStack {
                            Spacer()
                            ProgressView("Please wait...")
                            Spacer()
                        }
                        .scrollContentBackground(.hidden)

                    }
                }
            }
            .navigationTitle("Settings")
            .toolbarColorScheme(.dark, for: .navigationBar)
            // Fill the form (and the switches) from the saved profile.
            .onAppear { vm.load(from: session.profile) }
            .onChange(of: session.profile) { _, newProfile in
                vm.load(from: newProfile)   // handles the profile arriving after the screen opens
            }
            // Save a switch as soon as it changes.
            .onChange(of: vm.prefs) { _, _ in
                guard let uid = session.userID else { return }
                Task { await vm.autoSavePreferences(uid: uid) }
            }
            .confirmationDialog(
                "Delete your account?",
                isPresented: $showDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button("Delete Account", role: .destructive) {
                    Task {
                        await vm.deleteAccount(session: session)
                    }
                }

                Button("Cancel", role: .cancel) {}
            } message: {
                Text(
                    "This action may permanently delete your account and its associated data."
                )
            }
        }
        .scrollContentBackground(.hidden)
    }
}
// MARK: - Testing Github
