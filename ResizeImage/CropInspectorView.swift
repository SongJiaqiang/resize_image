import ResizeImageCore
import SwiftUI

struct CropInspectorView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    filterPills
                    if model.inspectorFilter == .all || model.inspectorFilter == .social {
                        presetSection(
                            title: "社交媒体模板",
                            accessory: "6项预设",
                            presets: PresetCatalog.social
                        )
                    }
                    if model.inspectorFilter == .all || model.inspectorFilter == .screen {
                        presetSection(
                            title: "屏幕尺寸预设",
                            accessory: "Mac / iPhone / iPad",
                            presets: PresetCatalog.screen
                        )
                    }
                    if model.inspectorFilter == .ratio {
                        ratioSection
                    }
                    fineTuneSection
                }
                .padding(16)
            }
            Hairline()
            ExportDockView()
        }
    }

    private var filterPills: some View {
        HStack(spacing: 6) {
            ForEach(InspectorFilter.allCases) { filter in
                Button {
                    model.inspectorFilter = filter
                } label: {
                    Text(filter.title)
                        .font(.studio(11, weight: .semibold))
                        .foregroundStyle(model.inspectorFilter == filter ? Color.white : Theme.textSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(model.inspectorFilter == filter ? Theme.systemBlue : Color(hex: 0xF1F3F6))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func presetSection(title: String, accessory: String, presets: [CropPreset]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.studio(12, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text(accessory)
                    .font(.studio(11))
                    .foregroundStyle(Theme.textTertiary)
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(presets) { preset in
                    presetCard(preset)
                }
            }
        }
    }

    private var ratioSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("常用比例")
                .font(.studio(12, weight: .semibold))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 8)], spacing: 8) {
                ForEach(PresetCatalog.ratios) { preset in
                    Button {
                        model.applyPreset(id: preset.id)
                    } label: {
                        Text(preset.ratioLabel)
                            .font(.mono(12, weight: .semibold))
                            .foregroundStyle(model.selectedPresetID == preset.id ? Theme.systemBlue : Theme.textPrimary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(model.selectedPresetID == preset.id ? Theme.blueTint : Color(hex: 0xF7F8FA))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(model.selectedPresetID == preset.id ? Theme.systemBlue : Theme.hairline, lineWidth: 1)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func presetCard(_ preset: CropPreset) -> some View {
        let selected = model.selectedPresetID == preset.id
        return Button {
            model.applyPreset(id: preset.id)
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(preset.name)
                    .font(.studio(12, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text("\(preset.ratioLabel)  ·  \(preset.pixelSize?.compactLabel ?? "")")
                    .font(.mono(10, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? Theme.blueTint : Color(hex: 0xF8F9FB))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(selected ? Theme.systemBlue : Theme.hairline, lineWidth: selected ? 1.5 : 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var fineTuneSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("裁剪参数微调")
                    .font(.studio(12, weight: .semibold))
                Spacer()
                Button("重置") { model.resetCurrentMode() }
                    .font(.studio(11, weight: .medium))
                    .foregroundStyle(Theme.systemBlue)
                    .buttonStyle(.plain)
                    .help("快捷键 R")
            }

            HStack(spacing: 8) {
                orientationChip("竖屏", selected: !model.landscape) { model.setLandscape(false) }
                orientationChip("横屏", selected: model.landscape) { model.setLandscape(true) }
                Spacer()
                Toggle(isOn: Binding(
                    get: { model.freeform },
                    set: { model.setFreeform($0) }
                )) {
                    Text("自由比例")
                        .font(.studio(11, weight: .medium))
                }
                .toggleStyle(.switch)
                .controlSize(.mini)
            }

            HStack(spacing: 8) {
                labeledField("W", value: model.cropOutputSize.width) { model.setCropOutputWidth($0) }
                Text("×")
                    .font(.studio(12, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
                labeledField("H", value: model.cropOutputSize.height) { model.setCropOutputHeight($0) }
            }
        }
        .padding(12)
        .background(Color(hex: 0xF8F9FB))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func orientationChip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.studio(11, weight: .semibold))
                .foregroundStyle(selected ? Theme.systemBlue : Theme.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(selected ? Theme.blueTint : Color.white)
                .overlay(
                    Capsule().stroke(selected ? Theme.systemBlue.opacity(0.4) : Theme.hairline, lineWidth: 1)
                )
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func labeledField(_ label: String, value: Int, onChange: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.studio(11, weight: .semibold))
                .foregroundStyle(Theme.textTertiary)
            TextField("", value: Binding(
                get: { value },
                set: onChange
            ), format: .number)
            .textFieldStyle(.plain)
            .font(.mono(12, weight: .medium))
            .multilineTextAlignment(.trailing)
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
        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}
