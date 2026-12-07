//
//  GroupFormView.swift
//  Axolotls
//
//  Created by Stephanie Reed on 11/5/26.
//

import SwiftUI

struct GroupFormView: View {
    @Binding var name: String
    @Binding var description: String
    @Binding var mode: String
    @Binding var revealAt: Date
    @FocusState private var isInputFocused: Bool
    
    var body: some View {
        Form {
            Section("Group Name") {
                TextField("Name", text: $name)
                    .focused($isInputFocused)
            }
            
            Section("Description") {
                TextField("Description", text: $description, axis: .vertical)
                    .lineLimit(3...6)
                    .focused($isInputFocused)
            }
            
            // Part C, Version 2: five modes instead of the Travel switch (Sprint 5 user testing).
            Section {
                Picker("Mode", selection: modeSelection) {
                    ForEach(GroupMode.allCases) { option in
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(option.title)
                                Text(option.blurb)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: option.systemImage)
                        }
                        .tag(option)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } header: {
                Text("Mode")
            } footer: {
                Text("The mode decides what kind of photo prompts your group gets.")
            }

            Section("Details") {
                DatePicker(
                    "When will this event end?",
                    selection: $revealAt,
                    displayedComponents: [.date, .hourAndMinute])
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .onTapGesture {
            isInputFocused = false
        }
    }

    /// Groups saved before modes (or with no mode) show as Party until one is picked.
    private var modeSelection: Binding<GroupMode> {
        Binding(
            get: { GroupMode(stored: mode) ?? .party },
            set: { mode = $0.rawValue }
        )
    }
}
