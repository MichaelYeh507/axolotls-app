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
                Section {
                    TextField("Name", text: $name)
                } header : {
                    Text("Group Name").foregroundStyle(.white)
                }
                
                Section {
                    TextField("Description", text: $description, axis: .vertical)
                        .lineLimit(3...6)
                } header : {
                    Text("Description").foregroundStyle(.white)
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
                    Text("Mode").foregroundStyle(.white)
                } footer: {
                    Text("The mode decides what kind of photo prompts your group gets.")
                        .foregroundStyle(.gray)
                }

                Section {
                    DatePicker(
                        "When will this event end?",
                        selection: $revealAt,
                        displayedComponents: [.date, .hourAndMinute])
                } header: {
                    Text("Details").foregroundStyle(.white)
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.immediately)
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
