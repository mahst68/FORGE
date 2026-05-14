import SwiftUI
import AppKit

struct SettingsView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var portInput: String = ""

    var body: some View {
        @Bindable var controller = env.serverController

        Form {
            Section {
                LabeledContent("Server") {
                    Toggle(isOn: Binding(
                        get: { controller.isRunning },
                        set: { newValue in
                            Task {
                                if newValue { await controller.start() }
                                else { await controller.stop() }
                            }
                        }
                    )) {
                        Text(controller.isRunning ? "Running" : "Stopped")
                    }
                    .toggleStyle(.switch)
                    .disabled(controller.isBusy)
                }

                LabeledContent("Port") {
                    HStack {
                        TextField("8484", text: $portInput, prompt: Text("8484"))
                            .frame(maxWidth: 80)
                            .onSubmit { commitPort() }
                        Button("Apply") { commitPort() }
                            .disabled(portInput == String(controller.port))
                    }
                }

                if let lastError = controller.lastError {
                    Label(lastError, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                        .font(.callout)
                }
            } header: {
                Text("HTTP Server")
            }

            Section {
                urlRow(label: "Playlist", url: controller.playlistURL)
                urlRow(label: "EPG", url: controller.epgURL)
            } header: {
                Text("Endpoints")
            }

            Section {
                Button("Regenerate now") {
                    Task { await controller.regenerate() }
                }
                .disabled(controller.isBusy)
                Text("Files are also regenerated on demand when older than 5 minutes.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } header: {
                Text("Output Files")
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 480, minHeight: 360)
        .task {
            portInput = String(controller.port)
        }
    }

    @ViewBuilder
    private func urlRow(label: String, url: String) -> some View {
        LabeledContent(label) {
            HStack {
                Text(url)
                    .textSelection(.enabled)
                    .font(.system(.body, design: .monospaced))
                Spacer()
                Button {
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    pasteboard.setString(url, forType: .string)
                } label: {
                    Image(systemName: "doc.on.doc")
                }
                .buttonStyle(.borderless)
                .help("Copy URL")
            }
        }
    }

    private func commitPort() {
        let controller = env.serverController
        guard let parsed = Int(portInput.trimmingCharacters(in: .whitespaces)),
              parsed > 0, parsed < 65_536
        else {
            portInput = String(controller.port)
            return
        }
        Task { await controller.setPort(parsed) }
    }
}
