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
                    if model.sidebarExpanded {
                        AssetSidebarView()
                            .transition(.move(edge: .leading).combined(with: .opacity))
                    }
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
        .animation(.easeInOut(duration: 0.2), value: model.sidebarExpanded)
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
        if model.mode == .crop {
            CropInspectorView()
        } else {
            ResizeInspectorView()
        }
    }
}

struct FileDropContainer<Content: View>: NSViewRepresentable {
    var onTargetedChange: (Bool) -> Void
    var onDropURLs: ([URL]) -> Void
    let content: () -> Content

    func makeNSView(context: Context) -> DropContainerNSView<Content> {
        DropContainerNSView(
            rootView: content(),
            onTargetedChange: onTargetedChange,
            onDropURLs: onDropURLs
        )
    }

    func updateNSView(_ nsView: DropContainerNSView<Content>, context: Context) {
        nsView.onTargetedChange = onTargetedChange
        nsView.onDropURLs = onDropURLs
        nsView.hostingView.rootView = content()
    }
}

private enum DropPasteboardSupport {
    static let filenamesPasteboardType = NSPasteboard.PasteboardType("NSFilenamesPboardType")
    static let rawImageTypes: [(type: NSPasteboard.PasteboardType, ext: String)] = [
        (.png, "png"),
        (NSPasteboard.PasteboardType(UTType.jpeg.identifier), "jpg"),
        (NSPasteboard.PasteboardType(UTType.webP.identifier), "webp"),
        (NSPasteboard.PasteboardType(UTType.heic.identifier), "heic"),
        (.tiff, "tiff")
    ]
    static let supportedDraggedTypes: [NSPasteboard.PasteboardType] = {
        var types: [NSPasteboard.PasteboardType] = [
            .fileURL,
            filenamesPasteboardType
        ]
        types.append(contentsOf: rawImageTypes.map(\.type))
        for promiseType in NSFilePromiseReceiver.readableDraggedTypes {
            types.append(NSPasteboard.PasteboardType(promiseType))
        }
        return types
    }()
}

final class DropContainerNSView<Content: View>: NSView {
    let hostingView: NSHostingView<Content>
    var onTargetedChange: (Bool) -> Void
    var onDropURLs: ([URL]) -> Void

    private lazy var promiseQueue: OperationQueue = {
        let queue = OperationQueue()
        queue.name = "com.songjiaqiang.ResizeImage.dropPromiseQueue"
        queue.qualityOfService = .userInitiated
        return queue
    }()

    init(
        rootView: Content,
        onTargetedChange: @escaping (Bool) -> Void,
        onDropURLs: @escaping ([URL]) -> Void
    ) {
        self.hostingView = NSHostingView(rootView: rootView)
        self.onTargetedChange = onTargetedChange
        self.onDropURLs = onDropURLs
        super.init(frame: .zero)

        hostingView.sizingOptions = []
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(hostingView)
        NSLayoutConstraint.activate([
            hostingView.leadingAnchor.constraint(equalTo: leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: trailingAnchor),
            hostingView.topAnchor.constraint(equalTo: topAnchor),
            hostingView.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        registerForDraggedTypes(DropPasteboardSupport.supportedDraggedTypes)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        let accepted = canAcceptDrop(from: sender.draggingPasteboard)
        setTargeted(accepted)
        return accepted ? .copy : []
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        canAcceptDrop(from: sender.draggingPasteboard) ? .copy : []
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        setTargeted(false)
    }

    override func draggingEnded(_ sender: NSDraggingInfo) {
        setTargeted(false)
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        canAcceptDrop(from: sender.draggingPasteboard)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        setTargeted(false)
        let pasteboard = sender.draggingPasteboard

        let directURLs = extractFileURLs(from: pasteboard)
        if !directURLs.isEmpty {
            deliver(urls: directURLs)
            return true
        }

        if let receivers = pasteboard.readObjects(forClasses: [NSFilePromiseReceiver.self], options: nil) as? [NSFilePromiseReceiver],
           !receivers.isEmpty {
            receivePromisedFiles(receivers)
            return true
        }

        if let tempImageURL = extractRawImageURL(from: pasteboard) {
            deliver(urls: [tempImageURL])
            return true
        }

        return false
    }

    private func setTargeted(_ targeted: Bool) {
        DispatchQueue.main.async { [weak self] in
            self?.onTargetedChange(targeted)
        }
    }

    private func deliver(urls: [URL]) {
        DispatchQueue.main.async { [weak self] in
            self?.onDropURLs(urls)
        }
    }

    private func canAcceptDrop(from pasteboard: NSPasteboard) -> Bool {
        if pasteboard.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) {
            return true
        }
        if let types = pasteboard.types {
            if types.contains(.fileURL) || types.contains(DropPasteboardSupport.filenamesPasteboardType) {
                return true
            }
            if DropPasteboardSupport.rawImageTypes.contains(where: { types.contains($0.type) }) {
                return true
            }
        }
        if pasteboard.canReadObject(forClasses: [NSFilePromiseReceiver.self], options: nil) {
            return true
        }
        return false
    }

    private func extractFileURLs(from pasteboard: NSPasteboard) -> [URL] {
        var resolvedFromObjects: [URL] = []
        if let rawURLs = pasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL] {
            resolvedFromObjects = rawURLs
                .map(ImageEngine.normalizeFileURL)
                .filter { $0.isFileURL && !$0.path.isEmpty }
        }

        var resolvedFromFilenames: [URL] = []
        if let filenames = pasteboard.propertyList(forType: DropPasteboardSupport.filenamesPasteboardType) as? [String] {
            resolvedFromFilenames = filenames
                .filter { !$0.isEmpty }
                .map { URL(fileURLWithPath: $0).standardizedFileURL }
        }

        if !resolvedFromObjects.isEmpty && resolvedFromObjects.count >= resolvedFromFilenames.count {
            return resolvedFromObjects
        }
        if !resolvedFromFilenames.isEmpty {
            return resolvedFromFilenames
        }

        var fallback: [URL] = []
        for item in pasteboard.pasteboardItems ?? [] {
            if let data = item.data(forType: .fileURL),
               let url = Self.resolveURL(from: data) {
                fallback.append(url)
            } else if let str = item.string(forType: .fileURL),
                      let url = Self.resolveURL(from: str) {
                fallback.append(url)
            }
        }
        return fallback
    }

    private static func resolveURL(from data: Data) -> URL? {
        if let url = URL(dataRepresentation: data, relativeTo: nil) {
            let normalized = ImageEngine.normalizeFileURL(url)
            if normalized.isFileURL && !normalized.path.isEmpty {
                return normalized
            }
        }
        if let string = String(data: data, encoding: .utf8) {
            return resolveURL(from: string)
        }
        return nil
    }

    private static func resolveURL(from rawString: String) -> URL? {
        let trimmed = rawString.trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters))
        guard !trimmed.isEmpty else { return nil }
        if let url = URL(string: trimmed), url.isFileURL {
            let normalized = ImageEngine.normalizeFileURL(url)
            if normalized.isFileURL && !normalized.path.isEmpty {
                return normalized
            }
        }
        if trimmed.hasPrefix("/") {
            return URL(fileURLWithPath: trimmed).standardizedFileURL
        }
        return nil
    }

    private func receivePromisedFiles(_ receivers: [NSFilePromiseReceiver]) {
        let destination = Self.dropTemporaryDirectory()
        let group = DispatchGroup()
        let collector = IndexedURLCollector(count: receivers.count)

        for (index, receiver) in receivers.enumerated() {
            group.enter()
            receiver.receivePromisedFiles(
                atDestination: destination,
                options: [:],
                operationQueue: promiseQueue
            ) { fileURL, error in
                defer { group.leave() }
                if error == nil {
                    collector.set(ImageEngine.normalizeFileURL(fileURL), at: index)
                }
            }
        }

        group.notify(queue: .main) { [weak self] in
            self?.onDropURLs(collector.snapshot())
        }
    }

    private func extractRawImageURL(from pasteboard: NSPasteboard) -> URL? {
        for entry in DropPasteboardSupport.rawImageTypes {
            if let data = pasteboard.data(forType: entry.type), !data.isEmpty {
                let destination = Self.dropTemporaryDirectory()
                    .appendingPathComponent("dropped-\(UUID().uuidString).\(entry.ext)")
                do {
                    try data.write(to: destination, options: .atomic)
                    return destination
                } catch {
                    continue
                }
            }
        }
        return nil
    }

    private static func dropTemporaryDirectory() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ResizeImageDrops", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}

final class IndexedURLCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var slots: [URL?]

    init(count: Int) {
        self.slots = Array(repeating: nil, count: count)
    }

    func set(_ url: URL, at index: Int) {
        lock.lock()
        if slots.indices.contains(index) {
            slots[index] = url
        }
        lock.unlock()
    }

    func snapshot() -> [URL] {
        lock.lock()
        defer { lock.unlock() }
        return slots.compactMap { $0 }
    }
}
