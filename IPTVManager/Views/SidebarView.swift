import SwiftUI

struct SidebarView: View {
    @Binding var selection: SidebarSelection?
    @Environment(AppEnvironment.self) private var env

    @State private var providersVM: ProvidersViewModel?
    @State private var groupsVM: GroupsViewModel?
    @State private var showingAddProvider = false
    @State private var syncingProviderId: String?
    @State private var lastSyncError: String?

    var body: some View {
        List(selection: $selection) {
            providersSection
            groupsSection
        }
        .listStyle(.sidebar)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingAddProvider = true
                } label: {
                    Label("Add Provider", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showingAddProvider) {
            AddProviderSheet()
        }
        .alert("Sync failed", isPresented: Binding(
            get: { lastSyncError != nil },
            set: { if !$0 { lastSyncError = nil } }
        )) {
            Button("OK") { lastSyncError = nil }
        } message: {
            Text(lastSyncError ?? "")
        }
        .task {
            providersVM = ProvidersViewModel(repository: env.providerRepository())
            groupsVM = GroupsViewModel(repository: env.channelRepository())
            await observe()
        }
    }

    // MARK: - Sections

    @ViewBuilder
    private var providersSection: some View {
        Section("Providers") {
            if let providersVM, providersVM.providers.isEmpty {
                Text("No providers yet")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            ForEach(providersVM?.providers ?? []) { provider in
                providerRow(provider)
                    .tag(SidebarSelection.provider(provider.id))
            }
        }
    }

    @ViewBuilder
    private var groupsSection: some View {
        Section("Groups") {
            if let groupsVM, groupsVM.groups.isEmpty {
                Text("No groups yet")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            ForEach(groupsVM?.groups ?? []) { group in
                HStack {
                    Image(systemName: "folder")
                        .foregroundStyle(.secondary)
                    Text(group.name)
                    Spacer()
                    Text("\(group.count)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .tag(SidebarSelection.group(group.name))
            }
        }
    }

    @ViewBuilder
    private func providerRow(_ provider: Provider) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(provider.name)
                if let lastSync = provider.lastSyncedAt {
                    Text("Synced \(lastSync, style: .relative) ago")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Never synced")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if syncingProviderId == provider.id {
                ProgressView().controlSize(.small)
            } else {
                Button {
                    Task { await sync(provider) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("Sync this provider")
            }
        }
    }

    // MARK: - Actions

    private func sync(_ provider: Provider) async {
        syncingProviderId = provider.id
        defer { syncingProviderId = nil }
        do {
            _ = try await env.providerSync.sync(provider: provider)
        } catch {
            lastSyncError = "\(error)"
        }
    }

    private func observe() async {
        guard let providersVM, let groupsVM else { return }

        await withTaskGroup(of: Void.self) { group in
            group.addTask { @MainActor in
                do {
                    for try await values in providersVM.observation() {
                        providersVM.providers = values
                    }
                } catch { /* observation ends quietly */ }
            }
            group.addTask { @MainActor in
                do {
                    for try await values in groupsVM.observation() {
                        groupsVM.update(from: values)
                    }
                } catch { }
            }
        }
    }
}
