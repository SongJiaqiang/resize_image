import AppKit
import ResizeImageCore
import SwiftUI
import UniformTypeIdentifiers

struct AssetSidebarView: View {
    @EnvironmentObject private var model: AppModel
    @State private var dragStartWidth: CGFloat?

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                header
                Hairline()
                dropZone
                    .padding(.horizontal, 12)
                    .padding(.top, 10)
                selectionBar
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(model.assets) { asset in
                            assetRow(asset)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 8)
                }
                Hairline()
                footer
            }
            .frame(width: model.sidebarWidth)
            .background(Theme.cardSurface)

            Rectangle()
                .fill(Theme.hairline)
                .frame(width: 1)
                .overlay(
                    Rectangle()
                        .fill(Color.clear)
                        .frame(width: 8)
                        .contentShape(Rectangle())
                        .gesture(resizeGesture)
                        .onHover { hovering in
                            if hovering {
                                NSCursor.resizeLeftRight.push()
                            } else {
                                NSCursor.pop()
                            }
                        }
                )
        }
    }

    private var header: some View {
        HStack {
            Text("素材栏")
                .font(.studio(13, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
            Text("\(model.assets.count)")
                .font(.mono(11, weight: .semibold))
                .foregroundStyle(Theme.textTertiary)
            Spacer()
            Button("全选") { model.selectAllAssets() }
                .font(.studio(11, weight: .medium))
                .foregroundStyle(Theme.systemBlue)
                .buttonStyle(.plain)
            Button("清空") { model.clearLibrary() }
                .font(.studio(11, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var dropZone: some View {
        VStack(spacing: 4) {
            Image(systemName: "square.and.arrow.down")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.systemBlue)
            Text("拖放多张图片导入")
                .font(.studio(11, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Text("支持一次拖入多图 · JPG/PNG/HEIC")
                .font(.studio(10))
                .foregroundStyle(Theme.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(model.isDropTargeted ? Theme.blueTint : Color(hex: 0xF8F9FB))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                .foregroundStyle(model.isDropTargeted ? Theme.systemBlue : Theme.hairline)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .onTapGesture(perform: model.openPanel)
    }

    private var selectionBar: some View {
        HStack {
            Text("已选 \(model.selectedCount) 张 · 叠放 60%")
                .font(.studio(11, weight: .medium))
                .foregroundStyle(Theme.systemBlue)
            Spacer()
            Button("反选") { model.invertSelection() }
                .font(.studio(11, weight: .medium))
                .foregroundStyle(Theme.systemBlue)
                .buttonStyle(.plain)
        }
    }

    private func assetRow(_ asset: AssetItem) -> some View {
        let selected = model.selection.selectedIDs.contains(asset.id)
        let focused = model.focusedID == asset.id
        return HStack(spacing: 8) {
            Button {
                model.toggleSelection(asset.id)
            } label: {
                Image(systemName: selected ? "checkmark.square.fill" : "square")
                    .foregroundStyle(selected ? Theme.systemBlue : Theme.textTertiary)
                    .font(.system(size: 14, weight: .semibold))
            }
            .buttonStyle(.plain)

            Image(nsImage: asset.thumbnail)
                .resizable()
                .scaledToFill()
                .frame(width: 36, height: 36)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(asset.displayName)
                    .font(.studio(11, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text("\(asset.pixelSize.width)×\(asset.pixelSize.height) · \(AspectRatioLabel.display(for: asset.pixelSize))")
                    .font(.mono(10, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                Text(FileSizeFormat.label(bytes: asset.fileSize))
                    .font(.mono(10))
                    .foregroundStyle(Theme.textTertiary)
            }
            Spacer(minLength: 0)
            Button {
                model.removeAsset(asset.id)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.textTertiary)
            }
            .buttonStyle(.plain)
            .help("移除")
        }
        .padding(8)
        .background(focused ? Theme.blueTint : Color(hex: 0xF8F9FB))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(focused ? Theme.systemBlue.opacity(0.45) : Theme.hairline, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture {
            model.focusAsset(asset.id)
        }
    }

    private var footer: some View {
        HStack {
            Text("⌘⌥S 收起素材栏")
                .font(.studio(10))
                .foregroundStyle(Theme.textTertiary)
            Spacer()
            Text("宽 \(Int(model.sidebarWidth))px")
                .font(.mono(10))
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var resizeGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                if dragStartWidth == nil {
                    dragStartWidth = model.sidebarWidth
                }
                let next = (dragStartWidth ?? model.sidebarWidth) + value.translation.width
                model.sidebarWidth = min(max(next, Theme.sidebarMinWidth), Theme.sidebarMaxWidth)
            }
            .onEnded { _ in
                dragStartWidth = nil
            }
    }
}
