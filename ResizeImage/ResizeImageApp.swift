import SwiftUI

@main
struct ResizeImageApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .preferredColorScheme(.light)
                .frame(minWidth: 1120, minHeight: 740)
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
        }
    }
}
