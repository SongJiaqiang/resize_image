import AppKit
import ResizeImageCore
import SwiftUI

struct CanvasWorkspaceView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.canvasMat
            imageStage
            VStack {
                if model.queue.count > 1 {
                    queueStrip
                        .padding(.top, 12)
                }
                Spacer()
                bottomPill
                    .padding(.bottom, 16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var imageStage: some View {
        GeometryReader { proxy in
            if let image = model.previewImage {
                if model.zoomFit {
                    fittedCanvas(image: image, in: proxy.size)
                } else {
                    ScrollView([.horizontal, .vertical]) {
                        canvasContent(image: image, displaySize: CGSize(
                            width: model.workingPixelSize.width,
                            height: model.workingPixelSize.height
                        ))
                        .padding(40)
                    }
                }
            }
        }
    }

    private func fittedCanvas(image: NSImage, in size: CGSize) -> some View {
        let inset: CGFloat = 36
        let available = CGSize(width: max(1, size.width - inset * 2), height: max(1, size.height - inset * 2 - 36))
        let imageSize = CGSize(width: model.workingPixelSize.width, height: model.workingPixelSize.height)
        let scale = min(available.width / imageSize.width, available.height / imageSize.height)
        let display = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        return canvasContent(image: image, displaySize: display)
            .frame(width: size.width, height: size.height)
    }

    private func canvasContent(image: NSImage, displaySize: CGSize) -> some View {
        ZStack {
            Image(nsImage: image)
                .resizable()
                .interpolation(.high)
                .frame(width: displaySize.width, height: displaySize.height)
            if model.mode == .crop {
                CropOverlayView(displaySize: displaySize)
            }
        }
        .frame(width: displaySize.width, height: displaySize.height)
        .shadow(color: .black.opacity(0.28), radius: 18, y: 8)
    }

    private var bottomPill: some View {
        HStack(spacing: 12) {
            Text(model.mode == .crop ? model.cropPillText : model.resizePillText)
                .font(.mono(11, weight: .medium))
                .foregroundStyle(.white)
            if model.mode == .crop {
                Divider().frame(height: 14).overlay(Color.white.opacity(0.25))
                Button {
                    model.rotate(clockwise: false)
                } label: {
                    Image(systemName: "rotate.left")
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                .help("逆时针旋转 90°")
                Button {
                    model.rotate(clockwise: true)
                } label: {
                    Image(systemName: "rotate.right")
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
                .help("顺时针旋转 90°")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Theme.pillBackground)
        .clipShape(Capsule())
    }

    private var queueStrip: some View {
        HStack(spacing: 8) {
            ForEach(Array(model.queue.enumerated()), id: \.element.id) { index, item in
                Button {
                    model.selectQueue(index: index)
                } label: {
                    Text(item.displayName)
                        .font(.studio(11, weight: .medium))
                        .foregroundStyle(index == model.currentIndex ? Theme.systemBlue : .white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(index == model.currentIndex ? Color.white : Color.white.opacity(0.12))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(8)
        .background(Color.black.opacity(0.28))
        .clipShape(Capsule())
    }
}

struct CropOverlayView: View {
    @EnvironmentObject private var model: AppModel
    var displaySize: CGSize
    @State private var activeHandle: CropHandle?
    @State private var dragStart: CropRect?

    var body: some View {
        let scaleX = displaySize.width / CGFloat(model.workingPixelSize.width)
        let scaleY = displaySize.height / CGFloat(model.workingPixelSize.height)
        let rect = CGRect(
            x: model.cropRect.x * scaleX,
            y: model.cropRect.y * scaleY,
            width: model.cropRect.width * scaleX,
            height: model.cropRect.height * scaleY
        )

        ZStack(alignment: .topLeading) {
            CropDimMask(crop: rect, canvas: displaySize)
            Rectangle()
                .stroke(Color.white, lineWidth: 1.5)
                .frame(width: rect.width, height: rect.height)
                .offset(x: rect.minX, y: rect.minY)

            thirdsGrid(in: rect)

            ForEach(handlePoints(in: rect)) { item in
                handleView
                    .position(item.point)
                    .gesture(dragGesture(handle: item.handle, scaleX: scaleX, scaleY: scaleY))
            }

            Color.clear
                .frame(width: rect.width, height: rect.height)
                .offset(x: rect.minX, y: rect.minY)
                .contentShape(Rectangle())
                .gesture(dragGesture(handle: .move, scaleX: scaleX, scaleY: scaleY))
        }
        .frame(width: displaySize.width, height: displaySize.height)
    }

    private var handleView: some View {
        Circle()
            .fill(Color.white)
            .frame(width: 10, height: 10)
            .overlay(Circle().stroke(Color.black.opacity(0.15), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.25), radius: 1, y: 0.5)
    }

    private func thirdsGrid(in rect: CGRect) -> some View {
        Path { path in
            for i in 1...2 {
                let x = rect.minX + rect.width * CGFloat(i) / 3
                path.move(to: CGPoint(x: x, y: rect.minY))
                path.addLine(to: CGPoint(x: x, y: rect.maxY))
                let y = rect.minY + rect.height * CGFloat(i) / 3
                path.move(to: CGPoint(x: rect.minX, y: y))
                path.addLine(to: CGPoint(x: rect.maxX, y: y))
            }
        }
        .stroke(Color.white.opacity(0.55), lineWidth: 0.6)
    }

    private func handlePoints(in rect: CGRect) -> [CropHandlePoint] {
        [
            CropHandlePoint(handle: .topLeft, point: CGPoint(x: rect.minX, y: rect.minY)),
            CropHandlePoint(handle: .top, point: CGPoint(x: rect.midX, y: rect.minY)),
            CropHandlePoint(handle: .topRight, point: CGPoint(x: rect.maxX, y: rect.minY)),
            CropHandlePoint(handle: .left, point: CGPoint(x: rect.minX, y: rect.midY)),
            CropHandlePoint(handle: .right, point: CGPoint(x: rect.maxX, y: rect.midY)),
            CropHandlePoint(handle: .bottomLeft, point: CGPoint(x: rect.minX, y: rect.maxY)),
            CropHandlePoint(handle: .bottom, point: CGPoint(x: rect.midX, y: rect.maxY)),
            CropHandlePoint(handle: .bottomRight, point: CGPoint(x: rect.maxX, y: rect.maxY))
        ]
    }

    private func dragGesture(handle: CropHandle, scaleX: CGFloat, scaleY: CGFloat) -> some Gesture {
        DragGesture()
            .onChanged { value in
                if dragStart == nil {
                    dragStart = model.cropRect
                    activeHandle = handle
                }
                guard let start = dragStart else { return }
                let dx = Double(value.translation.width / scaleX)
                let dy = Double(value.translation.height / scaleY)
                let next = CropGeometry.resized(
                    start,
                    handle: handle,
                    dx: dx,
                    dy: dy,
                    image: model.workingPixelSize,
                    lockedAspect: model.lockedAspect
                )
                model.updateCropRect(next)
            }
            .onEnded { _ in
                dragStart = nil
                activeHandle = nil
            }
    }
}

struct CropHandlePoint: Identifiable {
    var id: CropHandle { handle }
    var handle: CropHandle
    var point: CGPoint
}

struct CropDimMask: View {
    var crop: CGRect
    var canvas: CGSize

    var body: some View {
        Path { path in
            path.addRect(CGRect(origin: .zero, size: canvas))
            path.addRect(crop)
        }
        .fill(Theme.overlayDim, style: FillStyle(eoFill: true))
    }
}
