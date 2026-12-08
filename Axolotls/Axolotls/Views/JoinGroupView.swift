//
//  JoinGroupView.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/7/26.
//

import SwiftUI

struct JoinGroupView: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel = JoinGroupViewModel()
    
    @State private var joinCode = ""
    @State private var isJoining = false
    @State private var errorMessage: String?    // copied from the view model, which isn't observable
    
    var isCodeComplete: Bool {
        joinCode.count == 6
    }
    
    var body: some View {
        ZStack {
            ScreenBackground()

            VStack {
                Text("Join Group").font(.largeTitle).bold()
                Form {
                    Section("Enter the 6-digit code to join a group") {
                        JoinCodeFormView(joinCode: $joinCode)
                    }
                }
                .frame(height: 150)
                .scrollContentBackground(.hidden)
                
                // Wrong code, already a member, or a network problem.
                if let errorMessage {
                    AuthMessage(text: errorMessage)
                        .padding(.horizontal)
                }

                Button("Join Group") {
                    Task {
                        isJoining = true
                        errorMessage = nil
                        let didJoin = await viewModel.joinGroup(joinCode: joinCode, userId: session.userID)
                        isJoining = false
                        if didJoin {
                            dismiss()
                        } else {
                            errorMessage = viewModel.errorMessage
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.roundedRectangle)
                .controlSize(.large)
                .disabled(!isCodeComplete || isJoining)
                .foregroundStyle(.black)
                .tint(AppTheme.coral)
            }
            .foregroundStyle(.white)
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity,
                alignment: .center
            )
            .onChange(of: joinCode) { _, _ in
                errorMessage = nil      // typing a new code clears the last error
            }
        }
    }
}
