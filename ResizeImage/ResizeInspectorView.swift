import ResizeImageCore
import SwiftUI

struct ResizeInspectorView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    multiplierSection
                    targetSection
                    outputSection
                }
                .padding(16)
            }
            Hairline()
            ExportDockView()
        }
    }

    private var multiplierSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("快捷倍率预设")
                    .font(.studio(12, weight: .semibold))
                Spacer()
                Text("当前 \(MultiplierFormat.token(model.resizeMultiplier))")
                    .font(.mono(11, weight: .medium))
                    .foregroundStyle(Theme.systemBlue)
            }
            HStack(spacing: 6) {
                ForEach(MultiplierPreset.allCases) { preset in
                    Button {
                        model.applyMultiplier(preset.rawValue)
                    } label: {
                        Text(preset.title)
                            .font(.mono(11, weight: .semibold))
                            .foregroundStyle(isSelected(preset.rawValue) ? Color.white : Theme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(isSelected(preset.rawValue) ? Theme.systemBlue : Color(hex: 0xF4F6F8))
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var targetSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("目标像素尺寸")
                    .font(.studio(12, weight: .semibold))
                Spacer()
                Button("恢复原图 \(model.cropStageSize.compactLabel)") {
                    model.restoreOriginalSize()
                }
                .font(.studio(11, weight: .medium))
                .foregroundStyle(Theme.systemBlue)
                .buttonStyle(.plain)
            }

            HStack(spacing: 8) {
                dimensionField(title: "宽 W", value: model.resizeTarget.width, action: model.setResizeWidth)
                dimensionField(title: "高 H", value: model.resizeTarget.height, action: model.setResizeHeight)
            }

            Button {
                model.aspectLocked.toggle()
            } label: {
                HStack {
                    Image(systemName: model.aspectLocked ? "lock.fill" : "lock.open")
                    Text("等比锁定  \(ratioLabel)")
                        .font(.studio(12, weight: .medium))
                    Spacer()
                    Text("快捷键 L")
                        .font(.studio(11))
                        .foregroundStyle(Theme.textTertiary)
                }
                .foregroundStyle(model.aspectLocked ? Theme.systemBlue : Theme.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(model.aspectLocked ? Theme.blueTint : Color(hex: 0xF7F8FA))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(model.aspectLocked ? Theme.systemBlue.opacity(0.35) : Theme.hairline, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("自定义缩放比例")
                        .font(.studio(11, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                    Spacer()
                    Text(ResizeMath.percentLabel(model.resizeMultiplier))
                        .font(.mono(11, weight: .semibold))
                        .foregroundStyle(Theme.systemBlue)
                }
                Slider(
                    value: Binding(
                        get: { model.resizeMultiplier },
                        set: { model.applyMultiplier($0) }
                    ),
                    in: 0.1...2.0
                )
                HStack {
                    Text("10%").font(.studio(10)).foregroundStyle(Theme.textTertiary)
                    Spacer()
                    Text("100%").font(.studio(10)).foregroundStyle(Theme.textTertiary)
                    Spacer()
                    Text("200%").font(.studio(10)).foregroundStyle(Theme.textTertiary)
                }
            }

            HStack {
                Text("预估体积变化")
                    .font(.studio(11, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
                Text(estimateText)
                    .font(.mono(11, weight: .semibold))
                    .foregroundStyle(Theme.success)
            }
            .padding(10)
            .background(Color(hex: 0xF3FBF5))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }

    private var outputSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("输出设置")
                .font(.studio(12, weight: .semibold))
            labeledPicker("缩放算法", selection: $model.algorithm) {
                ForEach(ScalingAlgorithm.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            labeledPicker("格式与质量", selection: $model.outputFormat) {
                Text(originalFormatLabel).tag(OutputFormat.original)
                Text("JPG · 90%").tag(OutputFormat.jpeg)
                Text("PNG").tag(OutputFormat.png)
                Text("WebP").tag(OutputFormat.webp)
            }
        }
    }

    private var originalFormatLabel: String {
        let ext = FilenameRules.normalizedExtension(model.bitmap?.originalExtension ?? "jpg").uppercased()
        if ext == "JPG" {
            return "原格式  JPG · 90%"
        }
        return "原格式  \(ext)"
    }

    private var ratioLabel: String {
        let size = model.cropStageSize
        let gcdValue = gcd(size.width, size.height)
        return "\(size.width / gcdValue):\(size.height / gcdValue)"
    }

    private var estimateText: String {
        guard let bitmap = model.bitmap else { return "" }
        let estimated = FileSizeFormat.estimateBytes(
            originalBytes: bitmap.fileSize,
            source: bitmap.pixelSize,
            target: model.resizeTarget,
            format: model.outputFormat == .original ? model.inferredOriginalFormat : model.outputFormat,
            quality: model.jpegQuality
        )
        return FileSizeFormat.changeSummary(from: bitmap.fileSize, to: estimated)
    }

    private func isSelected(_ value: Double) -> Bool {
        abs(model.resizeMultiplier - value) < 0.001
    }

    private func dimensionField(title: String, value: Int, action: @escaping (Int) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.studio(11, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
            HStack {
                TextField("", value: Binding(get: { value }, set: action), format: .number)
                    .textFieldStyle(.plain)
                    .font(.mono(13, weight: .semibold))
                Text("px")
                    .font(.studio(11))
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .background(Color.white)
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
        }
    }

    private func labeledPicker<Selection: Hashable, Content: View>(
        _ title: String,
        selection: Binding<Selection>,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack {
            Text(title)
                .font(.studio(12))
                .foregroundStyle(Theme.textSecondary)
            Spacer()
            Picker("", selection: selection, content: content)
                .labelsHidden()
                .frame(width: 168)
        }
    }

    private func gcd(_ a: Int, _ b: Int) -> Int {
        var x = abs(a)
        var y = abs(b)
        while y != 0 {
            let t = x % y
            x = y
            y = t
        }
        return max(x, 1)
    }
}
