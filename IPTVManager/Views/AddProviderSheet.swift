import SwiftUI

struct AddProviderSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppEnvironment.self) private var env
    @State private var viewModel: AddProviderViewModel?

    var body: some View {
        Group {
            if let viewModel {
                form(viewModel: viewModel)
            } else {
                ProgressView()
                    .padding(40)
            }
        }
        .task {
            if viewModel == nil {
                viewModel = AddProviderViewModel(providers: env.providerRepository())
            }
        }
        .frame(minWidth: 460, minHeight: 420)
    }

    @ViewBuilder
    private func form(viewModel: AddProviderViewModel) -> some View {
        @Bindable var vm = viewModel
        VStack(alignment: .leading, spacing: 16) {
            Text("Add Provider")
                .font(.title2).bold()

            Form {
                Picker("Kind", selection: $vm.kind) {
                    Text("Xtream Codes").tag(ProviderKind.xtream)
                    // Only Xtream is wired up for v1.
                    Text("M3U URL").tag(ProviderKind.m3u)
                    Text("XMLTV URL").tag(ProviderKind.xmltv)
                }
                .disabled(true)

                TextField("Name", text: $vm.name, prompt: Text("e.g. Acme IPTV"))
                TextField("Host", text: $vm.host, prompt: Text("e.g. iptv.example.com"))
                TextField("Port", value: $vm.port, format: .number.grouping(.never))
                TextField("Username", text: $vm.username)
                SecureField("Password", text: $vm.password)
            }

            if let status = vm.status {
                statusView(status)
            }

            Spacer()

            HStack {
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button {
                    Task {
                        let saved = await vm.testAndSave()
                        if saved { dismiss() }
                    }
                } label: {
                    if vm.isWorking {
                        ProgressView().controlSize(.small)
                    } else {
                        Text("Test & Save")
                    }
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .disabled(!vm.isValid || vm.isWorking)
            }
        }
        .padding(20)
    }

    @ViewBuilder
    private func statusView(_ status: AddProviderViewModel.Status) -> some View {
        switch status {
        case .success(let message):
            Label(message, systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .font(.callout)
        case .failure(let message):
            Label(message, systemImage: "xmark.octagon.fill")
                .foregroundStyle(.red)
                .font(.callout)
        }
    }
}
