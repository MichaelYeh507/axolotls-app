//
//  NewGroupView.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/5/26.
//
import SwiftUI

struct NewGroupView: View {
    @EnvironmentObject private var session: AppSession
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel = NewGroupViewModel()
    @State private var isWritingPrompts = false     // Part C: Gemini writes the group's photo prompts
    
    var body: some View {
        @Bindable var viewModel = viewModel
        
        NavigationStack {
            GroupFormView(
                name: $viewModel.name,
                description: $viewModel.description,
                mode: $viewModel.mode,
                revealAt: $viewModel.revealAt
            )
            .disabled(isWritingPrompts)     // the group is already saved, so edits here would be lost
            .navigationTitle("New Group")
            .toolbar {
                ToolbarItem(placement: .bottomBar) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .disabled(viewModel.isSaving || isWritingPrompts)
                }
                ToolbarItem(placement: .bottomBar) {
                    Button("Create") {
                        Task {
                            if await viewModel.createGroup(for: session.userID) {
                                if let group = viewModel.createdGroup {
                                    // Waits a few seconds at most; a group without Gemini prompts uses the built-in ones.
                                    isWritingPrompts = true
                                    await GroupPromptService().writePromptsForNewGroup(group)
                                    isWritingPrompts = false
                                }
                                dismiss()
                            }
                        }
                    }
                    .bold()
                    .disabled(!viewModel.isValid || viewModel.isSaving || isWritingPrompts)
                }
            }
            .overlay {
                if isWritingPrompts {
                    ProgressView("Writing photo prompts…")
                        .padding(24)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                }
            }
        }
        // Pushed from the Groups screen, so also hide Back (and swipe-back) while waiting.
        .navigationBarBackButtonHidden(isWritingPrompts)
    }
}
