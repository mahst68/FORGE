import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationSplitView {
            Text("Providers")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .navigationTitle("Providers")
        } content: {
            Text("Channels")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .navigationTitle("Channels")
        } detail: {
            Text("Detail")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .navigationTitle("Detail")
        }
        .navigationSplitViewStyle(.balanced)
    }
}

#Preview {
    ContentView()
}
