import SwiftUI
import UniformTypeIdentifiers

struct EmptyStateView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ZStack {
            Theme.canvasMat
            VStack(spacing: 18) {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [7, 6]))
                    .foregroundStyle(model.isDropTargeted ? Theme.systemBlue : Color.white.opacity(0.28))
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color.white.opacity(model.isDropTargeted ? 0.08 : 0.03))
                    )
                    .overlay(dropContent)
                    .frame(width: 520, height: 280)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var dropContent: some View {
        VStack(spacing: 12) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.7))
                .padding(14)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            Text("拖入图片开始裁剪或调整像素")
                .font(.studio(16, weight: .semibold))
                .foregroundStyle(.white)

            Text("支持 PNG · JPG · WebP · HEIC  |  批量或单张拖入")
                .font(.studio(12))
                .foregroundStyle(Color.white.opacity(0.62))

            Button(action: model.openPanel) {
                Text("选择本地图片…")
                    .font(.studio(13, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Theme.systemBlue)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
    }
}
