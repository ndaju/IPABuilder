import SwiftUI

struct ContentView: View {
    @Environment(BuildViewModel.self) private var viewModel
    @State private var helpExpanded = true

    var body: some View {
        @Bindable var viewModel = viewModel

        NavigationSplitView {
            historySidebar
        } detail: {
            detailView
        }
        .navigationTitle("IPABuilder")
        .toolbar {
            ToolbarItem {
                Button(action: { viewModel.openHelp() }) {
                    Image(systemName: "questionmark.circle")
                }
                .help("How to use IPABuilder")
            }
        }
        .sheet(isPresented: $viewModel.showWelcome) {
            welcomeSheet
        }
    }

    private var detailView: some View {
        @Bindable var viewModel = viewModel

        return VStack(alignment: .leading, spacing: 16) {
            Form {
                LabeledContent("Project Scheme Name") {
                    TextField("e.g. MyApp", text: $viewModel.schemeName)
                        .textFieldStyle(.roundedBorder)
                        .disabled(viewModel.isRunning)
                }

                LabeledContent("Project Folder Path") {
                    HStack(spacing: 8) {
                        TextField("Select your iOS project folder…", text: $viewModel.projectPath)
                            .textFieldStyle(.roundedBorder)
                            .disabled(viewModel.isRunning)
                        Button("Browse") {
                            viewModel.browseForProject()
                        }
                        .disabled(viewModel.isRunning)

                        Menu {
                            if viewModel.recentProjects.isEmpty {
                                Text("No recent projects")
                            } else {
                                ForEach(viewModel.recentProjects) { item in
                                    Button("\(item.scheme) — \(URL(fileURLWithPath: item.path).lastPathComponent)") {
                                        viewModel.selectRecent(item)
                                    }
                                }
                            }
                        } label: {
                            Text("Recent")
                        }
                        .disabled(viewModel.isRunning || viewModel.recentProjects.isEmpty)
                    }
                }

                LabeledContent("Output Folder") {
                    HStack(spacing: 8) {
                        TextField("Where the .ipa is saved", text: $viewModel.outputFolder)
                            .textFieldStyle(.roundedBorder)
                            .disabled(viewModel.isRunning)
                        Button("Browse") {
                            viewModel.browseForOutputFolder()
                        }
                        .disabled(viewModel.isRunning)
                    }
                }

            }
            .formStyle(.grouped)

            DisclosureGroup("How to use IPABuilder", isExpanded: $helpExpanded) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("IPABuilder builds an unsigned iOS .ipa from your Xcode project or workspace.")
                    Text("1. Enter your Project Scheme Name (e.g. MyApp).")
                    Text("2. Choose the Project Folder (Browse, Recent menu, or drag a folder onto this window).")
                    Text("3. Pick an Output Folder for the .ipa (defaults to Desktop).")
                    Text("4. Click \"Build & Create IPA\" (⌘B) — no password required.")
                    Text("Requires Xcode at /Applications/Xcode.app; builds run as your user using the selected toolchain.")
                        .foregroundStyle(.secondary)
                }
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4)
            }
            .padding(.horizontal, 4)

            statusBar

            HStack {
                Spacer()
                if viewModel.isRunning {
                    Button("Cancel") {
                        viewModel.cancel()
                    }
                    .keyboardShortcut(".", modifiers: .command)
                }
                Button {
                    viewModel.build()
                } label: {
                    if viewModel.isRunning {
                        HStack(spacing: 8) {
                            ProgressView().controlSize(.small)
                            Text("Building…")
                        }
                        .frame(minWidth: 150)
                    } else {
                        Text("Build & Create IPA")
                            .frame(minWidth: 150)
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!viewModel.isFormValid || viewModel.isRunning)
                .keyboardShortcut("b", modifiers: .command)
            }
        }
        .padding()
        .frame(minWidth: 620, minHeight: 460)
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            guard let provider = providers.first else { return false }
            _ = provider.loadObject(ofClass: URL.self) { url, _ in
                guard let url = url,
                      (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true else { return }
                Task { @MainActor in viewModel.projectPath = url.path }
            }
            return true
        }
    }

    private var historySidebar: some View {
        @Bindable var viewModel = viewModel

        return List(selection: $viewModel.selectedHistoryId) {
            if viewModel.history.isEmpty {
                Text("No build history yet")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(viewModel.history) { entry in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Image(systemName: resultIcon(entry.result))
                                .foregroundStyle(resultColor(entry.result))
                            Text(entry.scheme)
                                .font(.subheadline.bold())
                        }
                        Text(entry.date, style: .date)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        + Text(" ")
                        + Text(entry.date, style: .time)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .tag(entry.id)
                }
            }
        }
        .navigationTitle("History")
        .frame(minWidth: 200)
        .onChange(of: viewModel.selectedHistoryId) { _, newValue in
            if let id = newValue {
                viewModel.loadHistory(id: id)
            }
        }
    }

    private var welcomeSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "shippingbox.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Welcome to IPABuilder")
                        .font(.headline)
                    Text("Build unsigned iOS IPAs on your Mac")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text("IPABuilder automates building an unsigned (.ipa) from your Xcode project using xcodebuild. Builds run as your user — no administrator password is required.")
                        .font(.subheadline)

                    Text("How to build an IPA").font(.subheadline.bold())
                    Text("• Enter your Project Scheme Name (e.g. MyApp).")
                    Text("• Choose the Project Folder via Browse, the Recent menu, or by dragging a folder onto the window.")
                    Text("• Pick an Output Folder for the .ipa (defaults to Desktop).")
                    Text("• Click \"Build & Create IPA\" (⌘B). The build runs automatically — no password prompt.")

                    Text("What it supports").font(.subheadline.bold())
                    Text("• Xcode projects (.xcodeproj).")
                    Text("• Unsigned builds via CODE_SIGNING_ALLOWED=NO, Debug configuration, iphoneos SDK.")
                    Text("• Packages the built .app into Payload/ and zips it into <scheme>.ipa.")
                    Text("• Recent projects, build history, menu-bar quick build, and completion notifications.")

                    Text("Requirements").font(.subheadline.bold())
                    Text("• Xcode installed at /Applications/Xcode.app (or set via xcode-select).")
                    Text("• No administrator privileges needed — the build uses the selected Xcode toolchain directly.")
                }
                .font(.subheadline)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 320)

            HStack {
                Spacer()
                Button("Get Started") {
                    viewModel.dismissWelcome()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(minWidth: 460, minHeight: 480)
    }

    @ViewBuilder
    private var statusBar: some View {
        HStack(alignment: .center, spacing: 8) {
            switch viewModel.state {
            case .idle:
                Text("Ready. Enter your scheme and project folder, then click Build.")
                    .foregroundStyle(.secondary)
            case .running:
                ProgressView()
                    .controlSize(.small)
                Text(viewModel.status)
            case .success:
                Label(viewModel.status, systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .lineLimit(2)
            case .failure:
                Label(viewModel.status, systemImage: "xmark.circle.fill")
                    .foregroundStyle(.red)
                    .lineLimit(4)
            }
            Spacer()
        }
        .font(.subheadline)
        .frame(minHeight: 20, alignment: .leading)
    }

    private func resultIcon(_ result: String) -> String {
        switch result {
        case "success": return "checkmark.circle.fill"
        case "cancelled": return "xmark.circle"
        default: return "xmark.circle.fill"
        }
    }

    private func resultColor(_ result: String) -> Color {
        switch result {
        case "success": return .green
        case "cancelled": return .orange
        default: return .red
        }
    }
}

#Preview {
    ContentView()
        .environment(BuildViewModel.shared)
}
