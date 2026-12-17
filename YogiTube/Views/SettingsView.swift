import SwiftUI

struct SettingsView: View {
    @ObservedObject var settingsStore: YogiSettingsStore

    private var theme: YogiThemePreset { settingsStore.settings.themePreset }

    var body: some View {
        Form {
            Section("Color Theme") {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(YogiThemePreset.allCases) { preset in
                        let selected = preset == settingsStore.settings.themePreset
                        Button {
                            settingsStore.settings.themePreset = preset
                        } label: {
                            VStack(spacing: 6) {
                                Circle()
                                    .fill(LinearGradient(colors: [preset.primary, preset.secondary], startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .frame(width: 28, height: 28)
                                Text(preset.rawValue)
                                    .font(.caption2.bold())
                                    .foregroundColor(theme.onBackground)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(selected ? preset.primary.opacity(0.2) : Color.white.opacity(0.05))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected ? preset.primary : Color.clear, lineWidth: 1.5))
                            .cornerRadius(12)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 4)
            }

            Section("Watch Experience") {
                Toggle("SponsorBlock Auto-Skip", isOn: $settingsStore.settings.sponsorBlockEnabled)
                Toggle("Hide Shorts", isOn: $settingsStore.settings.hideShorts)
                Toggle("Hide Comments", isOn: $settingsStore.settings.hideComments)
                Toggle("Background Audio Play", isOn: $settingsStore.settings.backgroundPlayEnabled)
            }

            Section("About") {
                HStack {
                    Text("App")
                    Spacer()
                    Text("YogiTube iOS v4.0.0").foregroundColor(.gray)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(theme.background.ignoresSafeArea())
    }
}
