import SwiftUI

struct ChannelListView: View {
    let selection: SidebarSelection?
    @Binding var selectedChannelId: Channel.ID?

    @Environment(AppEnvironment.self) private var env
    @State private var viewModel: ChannelsViewModel?

    var body: some View {
        VStack(spacing: 0) {
            searchBar
            Divider()
            if let viewModel {
                listBody(viewModel: viewModel)
            } else {
                ProgressView().frame(maxHeight: .infinity)
            }
        }
        .task {
            if viewModel == nil {
                viewModel = ChannelsViewModel(repository: env.channelRepository())
            }
        }
        .task(id: selection) {
            guard let viewModel else { return }
            do {
                for try await channels in viewModel.observation(for: selection) {
                    viewModel.channels = channels
                }
            } catch { /* observation ends */ }
        }
    }

    @ViewBuilder
    private var searchBar: some View {
        if let viewModel {
            @Bindable var vm = viewModel
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search channels", text: $vm.searchQuery)
                    .textFieldStyle(.plain)
                if !vm.searchQuery.isEmpty {
                    Button {
                        vm.searchQuery = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.borderless)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
    }

    @ViewBuilder
    private func listBody(viewModel: ChannelsViewModel) -> some View {
        let displayed = viewModel.displayedChannels
        if displayed.isEmpty {
            ContentUnavailableView(
                viewModel.searchQuery.isEmpty ? "No channels" : "No matches",
                systemImage: "tv",
                description: Text(viewModel.searchQuery.isEmpty
                                  ? "Sync a provider to populate channels."
                                  : "Try a different search term.")
            )
            .frame(maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(displayed) { channel in
                        ChannelRow(channel: channel, isSelected: selectedChannelId == channel.id)
                            .contentShape(Rectangle())
                            .onTapGesture { selectedChannelId = channel.id }
                        Divider()
                    }
                }
            }
            .overlay(alignment: .bottom) {
                Text("\(displayed.count) channel\(displayed.count == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.thinMaterial, in: Capsule())
                    .padding(.bottom, 8)
            }
        }
    }
}

// MARK: - Row

private struct ChannelRow: View {
    let channel: Channel
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            ChannelLogoView(urlString: channel.customLogoUrl)
                .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(channel.displayName)
                    .lineLimit(1)
                if let group = channel.groupName {
                    Text(group)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if channel.hidden {
                Image(systemName: "eye.slash")
                    .foregroundStyle(.secondary)
                    .help("Hidden from output")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(isSelected ? Color.accentColor.opacity(0.18) : Color.clear)
    }
}

private struct ChannelLogoView: View {
    let urlString: String?

    var body: some View {
        let url = urlString.flatMap(URL.init(string:))
        if let url {
            AsyncImage(url: url) { phase in
                switch phase {
                case .empty: placeholder
                case .success(let image): image.resizable().scaledToFit()
                case .failure: placeholder
                @unknown default: placeholder
                }
            }
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4)
                .fill(Color.secondary.opacity(0.12))
            Image(systemName: "tv")
                .foregroundStyle(.secondary)
        }
    }
}
