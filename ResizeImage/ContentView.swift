import AppKit
import ResizeImageCore
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.windowBackground.ignoresSafeArea()

            VStack(spacing: 0) {
                ToolbarView()
                Hairline()
                HStack(spacing: 0) {
                    workspace
                    if model.hasImage {
                        Rectangle()
                            .fill(Theme.hairline)
                            .frame(width: 1)
                        inspector
                            .frame(width: Theme.inspectorWidth)
                            .background(Theme.cardSurface)
                    }
                }
            }

            if let toast = model.toast {
                SuccessToastView(toast: toast)
                    .padding(.bottom, 28)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .background(Theme.windowBackground)
        .onDrop(of: [UTType.fileURL, UTType.image], isTargeted: $model.isDropTargeted, perform: handleDrop)
        .sheet(isPresented: $model.showCustomExport) {
            CustomExportSheet()
                .environmentObject(model)
        }
        .alert("无法完成操作", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("好", role: .cancel) { model.errorMessage = nil }
        } message: {
            Text(model.errorMessage ?? "")
        }
        .onAppear {
            NSApp.appearance = NSAppearance(named: .aqua)
        }
    }

    @ViewBuilder
    private var workspace: some View {
        if model.hasImage {
            CanvasWorkspaceView()
        } else {
            EmptyStateView()
        }
    }

    @ViewBuilder
    private var inspector: some View {
        if !model.hasImage {
            EmptyInspectorPlaceholder()
        } else if model.mode == .crop {
            CropInspectorView()
        } else {
            ResizeInspectorView()
        }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        let group = DispatchGroup()
        let collector = DropURLCollector()

        for provider in providers {
            group.enter()
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                defer { group.leave() }
                var resolved: URL?
                if let data = item as? Data {
                    resolved = URL(dataRepresentation: data, relativeTo: nil)
                } else if let url = item as? URL {
                    resolved = url
                } else if let string = item as? String {
                    resolved = URL(fileURLWithPath: string)
                }
                if let resolved {
                    collector.append(resolved)
                }
            }
        }

        group.notify(queue: .main) {
            model.load(urls: collector.snapshot())
        }
        return true
    }
}

final class DropURLCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var urls: [URL] = []

    func append(_ url: URL) {
        lock.lock()
        urls.append(url)
        lock.unlock()
    }

    func snapshot() -> [URL] {
        lock.lock()
        defer { lock.unlock() }
        return urls
    }
}

struct EmptyInspectorPlaceholder: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ResizeImage")
                .font(.studio(16, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
            Text("打开一张图片后，可在这里选择裁剪模板或像素缩放参数。")
                .font(.studio(12))
                .foregroundStyle(Theme.textSecondary)
            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
