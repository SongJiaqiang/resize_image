import ResizeImageCore
import SwiftUI

struct ToolbarView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                Color.clear.frame(width: 62, height: 1)
                Button(action: model.toggleSidebar) {
                    Image(systemName: "sidebar.left")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(model.sidebarExpanded ? Theme.systemBlue : Theme.textSecondary)
                        .frame(width: 28, height: 28)
                        .background(model.sidebarExpanded ? Theme.blueTint : Theme.cardSurface)
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .stroke(Theme.hairline, lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
                .help("展开或收起素材栏  ⌘⌥S")
                .keyboardShortcut("s", modifiers: [.command, .option])

                Button(action: model.openPanel) {
                    Label("添加图片", systemImage: "folder")
                        .font(.studio(12, weight: .medium))
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Theme.cardSurface)
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .stroke(Theme.hairline, lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
                .keyboardShortcut("o", modifiers: .command)

                if !model.assets.isEmpty {
                    Text(model.fileInfoBadge)
                        .font(.mono(11, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color(hex: 0xEEF1F5))
                        .clipShape(Capsule())
                }
            }

            Spacer()

            if !model.assets.isEmpty {
                modeSwitcher
            }

            Spacer()

            HStack(spacing: 10) {
                if model.hasImage {
                    zoomToggle
                    exportSplitButton
                }
            }
            .padding(.trailing, 14)
        }
        .frame(height: Theme.toolbarHeight)
        .background(Theme.windowBackground)
    }

    private var modeSwitcher: some View {
        HStack(spacing: 0) {
            modeButton(.crop, shortcut: "1")
            modeButton(.resize, shortcut: "2")
        }
        .padding(3)
        .background(Color(hex: 0xEEF1F5))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func modeButton(_ mode: EditorMode, shortcut: String) -> some View {
        Button {
            model.mode = mode
        } label: {
            HStack(spacing: 6) {
                Image(systemName: mode == .crop ? "crop" : "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 11, weight: .semibold))
                Text(mode.title)
                    .font(.studio(12, weight: .semibold))
            }
            .foregroundStyle(model.mode == mode ? Color.white : Theme.textSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(model.mode == mode ? Theme.systemBlue : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
        .help("快捷键 \(shortcut)")
    }

    private var zoomToggle: some View {
        HStack(spacing: 2) {
            Button(action: model.zoomOut) {
                Image(systemName: "minus")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(model.canZoomOut ? Theme.textSecondary : Theme.textTertiary.opacity(0.5))
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .disabled(!model.canZoomOut)
            .help("缩小 (⌘-)")

            Menu {
                Button("适应窗口    ⌘0") { model.setZoomFit() }
                Button("实际大小 (100%)    ⌘1") { model.setZoomActualSize() }
                Divider()
                ForEach([0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 3.0, 4.0], id: \.self) { level in
                    Button("\(Int(level * 100))%") {
                        model.setZoomScale(level)
                    }
                }
            } label: {
                Text(model.zoomPercentLabel)
                    .font(.mono(11, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(minWidth: 44)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 4)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("选择缩放比例（也支持触控板双指缩放或 ⌘+滚轮）")

            Button(action: model.zoomIn) {
                Image(systemName: "plus")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(model.canZoomIn ? Theme.textSecondary : Theme.textTertiary.opacity(0.5))
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .disabled(!model.canZoomIn)
            .help("放大 (⌘+)")

            Divider()
                .frame(height: 14)
                .padding(.horizontal, 2)

            zoomChip("适应", selected: model.zoomFit) { model.setZoomFit() }
        }
        .padding(3)
        .background(Theme.cardSurface)
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Theme.hairline, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func zoomChip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.studio(12, weight: .medium))
                .foregroundStyle(selected ? Theme.systemBlue : Theme.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(selected ? Theme.blueTint : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var exportSplitButton: some View {
        HStack(spacing: 0) {
            Button(action: model.exportToOriginalFolder) {
                Text("一键导出")
                    .font(.studio(12, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
            }
            .buttonStyle(.plain)
            .disabled(model.isExporting)

            Rectangle()
                .fill(Color.white.opacity(0.28))
                .frame(width: 1, height: 18)

            Menu {
                Button("自定义导出位置与文件名…    ⇧⌘E") {
                    model.prepareCustomExport()
                }
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 8)
            }
            .menuStyle(.borderlessButton)
            .frame(width: 28)
        }
        .background(Theme.systemBlue)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
