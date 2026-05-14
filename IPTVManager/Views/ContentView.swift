import SwiftUI

enum SidebarSelection: Hashable, Sendable {
    case provider(String)
    case group(String)
}

struct ContentView: View {
    @State private var sidebarSelection: SidebarSelection?
    @State private var selectedChannelId: Channel.ID?

    var body: some View {
        NavigationSplitView {
            SidebarView(selection: $sidebarSelection)
                .frame(minWidth: 220)
        } content: {
            ChannelListView(
                selection: sidebarSelection,
                selectedChannelId: $selectedChannelId
            )
            .frame(minWidth: 320)
        } detail: {
            if let selectedChannelId {
                ChannelDetailView(channelId: selectedChannelId)
                    .id(selectedChannelId)
                    .frame(minWidth: 360)
            } else {
                ContentUnavailableView(
                    "No Channel Selected",
                    systemImage: "tv",
                    description: Text("Pick a channel on the left to edit it.")
                )
            }
        }
        .onChange(of: sidebarSelection) { _, _ in
            // Clear stale channel selection when the sidebar selection changes,
            // since the new filter may not include the previously selected channel.
            selectedChannelId = nil
        }
    }
}

#Preview {
    ContentView()
}
