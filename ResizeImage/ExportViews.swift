import ResizeImageCore
import SwiftUI

struct ExportDockView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(model.isBatch ? "批量输出命名规则（自动追加参数）" : "输出文件名（自动追加参数）")
                .font(.studio(11))
                .foregroundStyle(Theme.textTertiary)
            Text(model.automaticFilename)
                .font(.mono(11, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(2)

            Toggle(isOn: $model.saveToOriginalFolder) {
                Text(model.isBatch ? "保存至各自原图目录  ·  \(model.sourceFolderLabel)" : "保存至原图目录  ·  \(model.sourceFolderLabel)")
                    .font(.studio(11))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }
            .toggleStyle(.checkbox)

            if let progress = model.exportProgressText {
                Text(progress)
                    .font(.studio(11, weight: .medium))
                    .foregroundStyle(Theme.systemBlue)
            }

            Button(action: model.exportToOriginalFolder) {
                Text(model.exportButtonTitle)
                    .font(.studio(13, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(Theme.systemBlue)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!model.hasImage || model.isExporting || model.selectedCount == 0)

            Button {
                model.prepareCustomExport()
            } label: {
                Text("自定义导出位置与文件名…  ⇧⌘E")
                    .font(.studio(12, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(Color(hex: 0xF4F6F8))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .background(Theme.cardSurface)
    }
}

struct CustomExportSheet: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("自定义导出")
                    .font(.studio(18, weight: .bold))
                Text("自由修改文件名、保存位置、输出格式与同名策略")
                    .font(.studio(12))
                    .foregroundStyle(Theme.textSecondary)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("文件名")
                    .font(.studio(12, weight: .semibold))
                HStack {
                    TextField("文件名", text: $model.customFilenameStem)
                        .textFieldStyle(.plain)
                        .font(.mono(13, weight: .medium))
                    Text(".\(currentExtension)")
                        .font(.mono(12, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color(hex: 0xF1F3F6))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .padding(10)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Theme.systemBlue, lineWidth: 1.5)
                )

                HStack(spacing: 6) {
                    Text("快捷追加:")
                        .font(.studio(11))
                        .foregroundStyle(Theme.textTertiary)
                    ForEach(FilenameChip.allCases) { chip in
                        Button(chip.title) {
                            model.customFilenameStem = FilenameRules.applyingChip(
                                currentStem: model.customFilenameStem,
                                chip: chip,
                                cropSlug: model.currentPlan.cropSlug,
                                multiplier: model.mode == .resize ? model.resizeMultiplier : nil,
                                outputSize: model.currentPlan.outputSize
                            )
                        }
                        .font(.studio(11, weight: .medium))
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("导出位置")
                    .font(.studio(12, weight: .semibold))
                radio("原图所在位置", selected: !model.useCustomDestination) {
                    model.useCustomDestination = false
                }
                HStack {
                    radio("自定义位置", selected: model.useCustomDestination) {
                        model.useCustomDestination = true
                    }
                    Spacer()
                    Text(customFolderLabel)
                        .font(.mono(11))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                    Button("选择…", action: model.chooseCustomFolder)
                        .controlSize(.small)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("格式与质量")
                    .font(.studio(12, weight: .semibold))
                Picker("", selection: $model.outputFormat) {
                    Text("原格式").tag(OutputFormat.original)
                    Text("JPG").tag(OutputFormat.jpeg)
                    Text("PNG").tag(OutputFormat.png)
                    Text("WebP").tag(OutputFormat.webp)
                }
                .pickerStyle(.segmented)

                if model.outputFormat == .jpeg || model.outputFormat == .original {
                    HStack {
                        Text("导出质量")
                            .font(.studio(12))
                        Slider(value: $model.jpegQuality, in: 0.4...1.0)
                        Text("\(Int((model.jpegQuality * 100).rounded()))%")
                            .font(.mono(12, weight: .semibold))
                            .frame(width: 40, alignment: .trailing)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("同名文件处理")
                    .font(.studio(12, weight: .semibold))
                Picker("", selection: $model.duplicatePolicy) {
                    Text("自动追加序号").tag(DuplicatePolicy.appendIndex)
                    Text("覆盖原文件").tag(DuplicatePolicy.overwrite)
                }
                .pickerStyle(.radioGroup)
            }

            HStack {
                Spacer()
                Button("取消") { model.showCustomExport = false }
                    .keyboardShortcut(.cancelAction)
                Button("导出图片") { model.exportCustom() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(22)
        .frame(width: 460)
        .background(Theme.cardSurface)
    }

    private var currentExtension: String {
        model.outputFormat.resolvedExtension(originalExtension: model.bitmap?.originalExtension ?? "jpg")
    }

    private var customFolderLabel: String {
        guard let url = model.customDestination else { return "未选择" }
        return url.path.replacingOccurrences(of: NSHomeDirectory(), with: "~")
    }

    private func radio(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(selected ? Theme.systemBlue : Theme.textTertiary)
                Text(title)
                    .font(.studio(12))
                    .foregroundStyle(Theme.textPrimary)
            }
        }
        .buttonStyle(.plain)
    }
}

struct SuccessToastView: View {
    @EnvironmentObject private var model: AppModel
    var toast: ExportToast

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Theme.success)
                .font(.system(size: 18, weight: .semibold))
            VStack(alignment: .leading, spacing: 2) {
                Text(toast.title)
                    .font(.studio(12, weight: .semibold))
                    .foregroundStyle(.white)
                Text("\(toast.filename)  ·  \(toast.sizeLabel)")
                    .font(.mono(11, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.75))
            }
            Button("在访达中显示") {
                model.revealInFinder(toast.fileURL)
            }
            .font(.studio(11, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.12))
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            .buttonStyle(.plain)

            Button {
                model.toast = nil
            } label: {
                Image(systemName: "xmark")
                    .foregroundStyle(Color.white.opacity(0.7))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(hex: 0x1C1E21).opacity(0.94))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(0.25), radius: 16, y: 8)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 6) {
                if model.toast == toast {
                    model.toast = nil
                }
            }
        }
    }
}
