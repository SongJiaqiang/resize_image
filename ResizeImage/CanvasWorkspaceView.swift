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
                if model.isBatch {
                    Text("居中叠放预览 · \(model.selectedCount) 张已选 · 60% 透明度")
                        .font(.studio(11, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.black.opacity(0.35))
                        .clipShape(Capsule())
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
            if model.previewImage != nil || !model.stackedPreviews.isEmpty {
                let computedFit = fitScale(in: proxy.size)
                let activeScale = model.zoomFit ? computedFit : model.zoomScale
                let displaySize = CGSize(
                    width: max(1, CGFloat(model.cropCanvasSize.width) * activeScale),
                    height: max(1, CGFloat(model.cropCanvasSize.height) * activeScale)
                )

                ScrollView([.horizontal, .vertical]) {
                    canvasContent(displaySize: displaySize)
                        .padding(.horizontal, 36)
                        .padding(.top, 36)
                        .padding(.bottom, 72)
                        .frame(
                            minWidth: proxy.size.width,
                            minHeight: proxy.size.height
                        )
                }
                .background(
                    CanvasZoomMonitor(
                        onZoomByFactor: { factor in
                            model.zoomBy(factor: factor)
                        }
                    )
                )
                .onAppear {
                    model.updateFitScale(computedFit)
                }
                .onChange(of: proxy.size) { _, newSize in
                    model.updateFitScale(fitScale(in: newSize))
                }
                .onChange(of: model.cropCanvasSize) { _, _ in
                    model.updateFitScale(fitScale(in: proxy.size))
                }
            }
        }
    }

    private func fitScale(in size: CGSize) -> Double {
        let inset: CGFloat = 36
        let available = CGSize(
            width: max(1, size.width - inset * 2),
            height: max(1, size.height - inset * 2 - 36)
        )
        let imageSize = CGSize(
            width: max(1, model.cropCanvasSize.width),
            height: max(1, model.cropCanvasSize.height)
        )
        return Double(min(available.width / imageSize.width, available.height / imageSize.height))
    }

    private func canvasContent(displaySize: CGSize) -> some View {
        ZStack {
            if model.isBatch {
                stackedImages(displaySize: displaySize)
            } else if let image = model.previewImage {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: displaySize.width, height: displaySize.height)
            }
            if model.mode == .crop {
                CropOverlayView(displaySize: displaySize)
            }
        }
        .frame(width: displaySize.width, height: displaySize.height)
        .shadow(color: .black.opacity(0.28), radius: 18, y: 8)
    }

    private func stackedImages(displaySize: CGSize) -> some View {
        ZStack {
            ForEach(model.stackedPreviews) { item in
                StackedPreviewLayer(
                    item: item,
                    canvas: model.cropCanvasSize,
                    displaySize: displaySize
                )
            }
        }
        .frame(width: displaySize.width, height: displaySize.height)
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

}

struct StackedPreviewLayer: View {
    var item: StackedPreview
    var canvas: PixelSize
    var displaySize: CGSize

    var body: some View {
        let placement = StackCropMath.placement(image: item.size, canvas: canvas)
        let scaleX = displaySize.width / CGFloat(canvas.width)
        let scaleY = displaySize.height / CGFloat(canvas.height)
        Image(nsImage: item.image)
            .resizable()
            .interpolation(.high)
            .frame(
                width: CGFloat(placement.displayWidth) * scaleX,
                height: CGFloat(placement.displayHeight) * scaleY
            )
            .opacity(StackCropMath.stackedOpacity)
            .position(
                x: (CGFloat(placement.originX) + CGFloat(placement.displayWidth) / 2) * scaleX,
                y: (CGFloat(placement.originY) + CGFloat(placement.displayHeight) / 2) * scaleY
            )
    }
}

struct CropOverlayView: View {
    @EnvironmentObject private var model: AppModel
    var displaySize: CGSize
    @State private var activeHandle: CropHandle?
    @State private var hoveredHandle: CropHandle?
    @State private var dragStart: CropRect?

    private let coordinateSpaceName = "cropCanvas"
    private let edgeHitPadding: CGFloat = 14

    var body: some View {
        let scaleX = displaySize.width / CGFloat(model.cropCanvasSize.width)
        let scaleY = displaySize.height / CGFloat(model.cropCanvasSize.height)
        let rect = CGRect(
            x: model.cropRect.x * scaleX,
            y: model.cropRect.y * scaleY,
            width: model.cropRect.width * scaleX,
            height: model.cropRect.height * scaleY
        )

        ZStack(alignment: .topLeading) {
            CropDimMask(crop: rect, canvas: displaySize)
                .allowsHitTesting(false)

            Rectangle()
                .stroke(Color.white, lineWidth: activeHandle == .move ? 2 : 1.5)
                .frame(width: rect.width, height: rect.height)
                .offset(x: rect.minX, y: rect.minY)
                .allowsHitTesting(false)

            thirdsGrid(in: rect)
                .allowsHitTesting(false)

            if (hoveredHandle == .move || activeHandle == .move),
               rect.width >= 64,
               rect.height >= 64 {
                moveIndicator
                    .position(x: rect.midX, y: rect.midY)
                    .allowsHitTesting(false)
            }

            ForEach(handlePoints(in: rect)) { item in
                handleView
                    .position(item.point)
                    .allowsHitTesting(false)
            }

            Color.clear
                .frame(
                    width: displaySize.width + edgeHitPadding * 2,
                    height: displaySize.height + edgeHitPadding * 2
                )
                .contentShape(Rectangle())
                .onContinuousHover(coordinateSpace: .named(coordinateSpaceName)) { phase in
                    switch phase {
                    case .active(let location):
                        let hit = hitTestHandle(at: location, in: rect)
                        hoveredHandle = hit
                        updateCursor(for: activeHandle ?? hit, isDragging: activeHandle != nil)
                    case .ended:
                        hoveredHandle = nil
                        if activeHandle == nil {
                            NSCursor.arrow.set()
                        }
                    }
                }
                .highPriorityGesture(
                    unifiedDragGesture(rect: rect, scaleX: scaleX, scaleY: scaleY)
                )
                .position(x: displaySize.width / 2, y: displaySize.height / 2)
        }
        .frame(width: displaySize.width, height: displaySize.height)
        .coordinateSpace(name: coordinateSpaceName)
        .onDisappear {
            NSCursor.arrow.set()
        }
    }

    private var moveIndicator: some View {
        Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(Color.black.opacity(activeHandle == .move ? 0.55 : 0.36))
            .overlay(Circle().stroke(Color.white.opacity(0.65), lineWidth: 1))
            .clipShape(Circle())
            .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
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

    private func hitTestHandle(at point: CGPoint, in rect: CGRect) -> CropHandle? {
        let hitRadius = max(6, min(edgeHitPadding, min(rect.width, rect.height) * 0.3))
        var closestHandle: CropHandle?
        var closestDistance = hitRadius

        for item in handlePoints(in: rect) {
            let distance = hypot(point.x - item.point.x, point.y - item.point.y)
            if distance <= closestDistance {
                closestDistance = distance
                closestHandle = item.handle
            }
        }
        if let closestHandle {
            return closestHandle
        }
        if rect.contains(point) {
            return .move
        }
        return nil
    }

    private func unifiedDragGesture(rect: CGRect, scaleX: CGFloat, scaleY: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(coordinateSpaceName))
            .onChanged { value in
                if dragStart == nil {
                    guard let hit = hitTestHandle(at: value.startLocation, in: rect) else { return }
                    dragStart = model.cropRect
                    activeHandle = hit
                    updateCursor(for: hit, isDragging: true)
                }
                guard let start = dragStart, let handle = activeHandle else { return }
                let dx = Double(value.translation.width / scaleX)
                let dy = Double(value.translation.height / scaleY)
                let next: CropRect
                if handle == .move {
                    next = CropGeometry.moved(
                        start,
                        dx: dx,
                        dy: dy,
                        image: model.cropCanvasSize
                    )
                } else {
                    next = CropGeometry.resized(
                        start,
                        handle: handle,
                        dx: dx,
                        dy: dy,
                        image: model.cropCanvasSize,
                        lockedAspect: model.lockedAspect
                    )
                }
                model.updateCropRect(next)
            }
            .onEnded { value in
                dragStart = nil
                activeHandle = nil
                let hit = hitTestHandle(at: value.location, in: rect)
                hoveredHandle = hit
                updateCursor(for: hit, isDragging: false)
            }
    }

    private func updateCursor(for handle: CropHandle?, isDragging: Bool) {
        switch handle {
        case .move:
            (isDragging ? NSCursor.closedHand : NSCursor.openHand).set()
        case .left, .right:
            NSCursor.resizeLeftRight.set()
        case .top, .bottom:
            NSCursor.resizeUpDown.set()
        case .topLeft, .topRight, .bottomLeft, .bottomRight:
            NSCursor.crosshair.set()
        case nil:
            NSCursor.arrow.set()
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

private struct CanvasZoomMonitor: NSViewRepresentable {
    var onZoomByFactor: (Double) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onZoomByFactor: onZoomByFactor)
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        context.coordinator.anchorView = view
        context.coordinator.installMonitor()
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.anchorView = nsView
        context.coordinator.onZoomByFactor = onZoomByFactor
    }

    static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
        coordinator.removeMonitor()
    }

    final class Coordinator {
        weak var anchorView: NSView?
        var onZoomByFactor: (Double) -> Void
        private var monitor: Any?

        init(onZoomByFactor: @escaping (Double) -> Void) {
            self.onZoomByFactor = onZoomByFactor
        }

        deinit {
            removeMonitor()
        }

        func installMonitor() {
            guard monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.magnify, .scrollWheel]) { [weak self] event in
                guard let self else { return event }
                return self.handle(event)
            }
        }

        func removeMonitor() {
            if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
        }

        private func handle(_ event: NSEvent) -> NSEvent? {
            guard let view = anchorView,
                  let window = view.window,
                  event.window === window,
                  window.attachedSheet == nil else {
                return event
            }
            let location = view.convert(event.locationInWindow, from: nil)
            guard view.bounds.contains(location) else {
                return event
            }

            switch event.type {
            case .magnify:
                let delta = Double(event.magnification)
                guard delta != 0 else { return nil }
                let factor = exp(delta)
                DispatchQueue.main.async { [weak self] in
                    self?.onZoomByFactor(factor)
                }
                return nil

            case .scrollWheel:
                let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
                guard modifiers.contains(.command) || modifiers.contains(.option) else {
                    return event
                }
                let rawDelta = event.isDirectionInvertedFromDevice
                    ? -Double(event.scrollingDeltaY)
                    : Double(event.scrollingDeltaY)
                guard rawDelta != 0 else { return nil }
                let sensitivity = event.hasPreciseScrollingDeltas ? 0.008 : 0.06
                let factor = exp(rawDelta * sensitivity)
                DispatchQueue.main.async { [weak self] in
                    self?.onZoomByFactor(factor)
                }
                return nil

            default:
                return event
            }
        }
    }
}
