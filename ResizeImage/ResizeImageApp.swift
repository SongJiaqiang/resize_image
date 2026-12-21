import SwiftUI

@main
struct ResizeImageApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            FileDropContainer(
                onTargetedChange: { model.isDropTargeted = $0 },
                onDropURLs: { model.load(urls: $0) }
            ) {
                ContentView()
                    .environmentObject(model)
                    .preferredColorScheme(.light)
            }
            .ignoresSafeArea()
            .frame(minWidth: 1120, minHeight: 740)
            .onOpenURL { url in
                model.load(urls: [url])
            }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1320, height: 840)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("打开图片") {
                    model.openPanel()
                }
                .keyboardShortcut("o", modifiers: .command)
            }
            CommandGroup(after: .saveItem) {
                Button("一键导出") {
                    model.exportToOriginalFolder()
                }
                .keyboardShortcut("e", modifiers: .command)
                .disabled(!model.hasImage || model.selectedCount == 0)

                Button("自定义导出位置与文件名…") {
                    model.prepareCustomExport()
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                .disabled(!model.hasImage || model.selectedCount == 0)
            }
            CommandMenu("编辑模式") {
                Button("裁剪") { model.mode = .crop }
                    .keyboardShortcut("1", modifiers: [])
                Button("像素缩放") { model.mode = .resize }
                    .keyboardShortcut("2", modifiers: [])
                Button("锁定比例") { model.toggleAspectLock() }
                    .keyboardShortcut("l", modifiers: [])
                Button("重置") { model.resetCurrentMode() }
                    .keyboardShortcut("r", modifiers: [])
                Button("展开或收起素材栏") { model.toggleSidebar() }
                    .keyboardShortcut("s", modifiers: [.command, .option])
            }
            CommandMenu("视图") {
                Button("放大") { model.zoomIn() }
                    .keyboardShortcut("=", modifiers: .command)
                    .disabled(!model.hasImage || !model.canZoomIn)
                Button("缩小") { model.zoomOut() }
                    .keyboardShortcut("-", modifiers: .command)
                    .disabled(!model.hasImage || !model.canZoomOut)
                Divider()
                Button("适应窗口") { model.setZoomFit() }
                    .keyboardShortcut("0", modifiers: .command)
                    .disabled(!model.hasImage)
                Button("实际大小 (100%)") { model.setZoomActualSize() }
                    .keyboardShortcut("1", modifiers: .command)
                    .disabled(!model.hasImage)
            }
        }
    }
}
