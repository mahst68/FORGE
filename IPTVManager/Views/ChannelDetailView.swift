import SwiftUI

struct ChannelDetailView: View {
    let channelId: Channel.ID
    @Environment(AppEnvironment.self) private var env
    @State private var viewModel: ChannelDetailViewModel?

    var body: some View {
        Group {
            if let viewModel {
                form(viewModel: viewModel)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task(id: channelId) {
            let channelsRepo = env.channelRepository()
            guard let channel = try? await channelsRepo.find(id: channelId) else {
                viewModel = nil
                return
            }
            let vm = ChannelDetailViewModel(
                channel: channel,
                channels: channelsRepo,
                rawStreams: env.rawStreamRepository(),
                epg: env.epgRepository()
            )
            await vm.load()
            viewModel = vm
        }
    }

    @ViewBuilder
    private func form(viewModel: ChannelDetailViewModel) -> some View {
        @Bindable var vm = viewModel
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                editingSection(vm: vm)
                rawStreamsSection(vm: vm)
                epgSection(vm: vm)
            }
            .padding(20)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Save") {
                    Task { await vm.save() }
                }
                .disabled(!vm.hasChanges || vm.isSaving)
                .keyboardShortcut("s", modifiers: .command)
            }
            ToolbarItem(placement: .cancellationAction) {
                Button("Revert") {
                    vm.revert()
                }
                .disabled(!vm.hasChanges)
            }
        }
        .navigationTitle(vm.channel.displayName)
    }

    @ViewBuilder
    private func editingSection(vm: ChannelDetailViewModel) -> some View {
        @Bindable var vm = vm
        GroupBox("Channel") {
            VStack(alignment: .leading, spacing: 12) {
                LabeledContent("Display Name") {
                    TextField("Display Name", text: $vm.draft.displayName)
                        .textFieldStyle(.roundedBorder)
                }
                LabeledContent("Group") {
                    TextField("Group", text: Binding(
                        get: { vm.draft.groupName ?? "" },
                        set: { vm.draft.groupName = $0.isEmpty ? nil : $0 }
                    ))
                    .textFieldStyle(.roundedBorder)
                }
                LabeledContent("Logo URL") {
                    TextField("Custom logo URL", text: Binding(
                        get: { vm.draft.customLogoUrl ?? "" },
                        set: { vm.draft.customLogoUrl = $0.isEmpty ? nil : $0 }
                    ))
                    .textFieldStyle(.roundedBorder)
                }
                Toggle("Hidden from output", isOn: $vm.draft.hidden)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Notes").font(.caption).foregroundStyle(.secondary)
                    TextEditor(text: Binding(
                        get: { vm.draft.notes ?? "" },
                        set: { vm.draft.notes = $0.isEmpty ? nil : $0 }
                    ))
                    .font(.body)
                    .frame(minHeight: 80)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(Color.secondary.opacity(0.3))
                    )
                }
                if let saveError = vm.saveError {
                    Label(saveError, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                        .font(.caption)
                }
            }
            .padding(8)
        }
    }

    @ViewBuilder
    private func rawStreamsSection(vm: ChannelDetailViewModel) -> some View {
        GroupBox("Mapped Streams") {
            if vm.rawStreams.isEmpty {
                Text("No raw streams mapped to this channel.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(8)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(vm.rawStreams) { raw in
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(raw.name).font(.body)
                                HStack(spacing: 6) {
                                    Text(raw.streamType.rawValue.uppercased())
                                        .font(.caption2)
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 1)
                                        .background(.tertiary, in: Capsule())
                                    if let group = raw.groupTitle {
                                        Text(group).font(.caption).foregroundStyle(.secondary)
                                    }
                                    if let tvg = raw.tvgId {
                                        Text("tvg-id: \(tvg)")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            Spacer()
                            if raw.deletedAt != nil {
                                Label("Removed upstream", systemImage: "exclamationmark.circle")
                                    .font(.caption)
                                    .foregroundStyle(.orange)
                            }
                        }
                    }
                }
                .padding(8)
            }
        }
    }

    @ViewBuilder
    private func epgSection(vm: ChannelDetailViewModel) -> some View {
        GroupBox("Next 6 hours") {
            if vm.upcomingPrograms.isEmpty {
                Text("No EPG matched for this channel yet.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(8)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(vm.upcomingPrograms) { program in
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Text(program.start, format: .dateTime.hour().minute())
                                .font(.system(.body, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .frame(width: 56, alignment: .leading)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(program.title)
                                if let desc = program.description {
                                    Text(desc)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }
                            }
                        }
                    }
                }
                .padding(8)
            }
        }
    }
}
