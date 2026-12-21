import SwiftUI

struct SleepTimerView: View {
    @EnvironmentObject var settings: AppSettings
    @ObservedObject var sleepTimer: SleepTimerManager
    @Environment(\.dismiss) private var dismiss

    @State private var customMinutes: Int = 20

    init(sleepTimer: SleepTimerManager) {
        self._sleepTimer = ObservedObject(wrappedValue: sleepTimer)
    }

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        NavigationStack {
            Form {
                if sleepTimer.isActive {
                    activeTimerSection
                }

                Section("Chọn nhanh thời gian") {
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(SleepTimerManager.presetMinutes, id: \.self) { minutes in
                            Button {
                                sleepTimer.startCountdown(minutes: minutes)
                                dismiss()
                            } label: {
                                Text("\(minutes)p")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 10)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(Color.orange.opacity(0.18))
                                    )
                                    .foregroundStyle(.orange)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)

                    Button {
                        sleepTimer.startEndOfVideo()
                        dismiss()
                    } label: {
                        HStack {
                            Label("Hết video hiện tại", systemImage: "film.stack")
                            Spacer()
                            if sleepTimer.isEndOfVideoMode {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.orange)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }

                Section("Tùy chỉnh số phút") {
                    Stepper(value: $customMinutes, in: 1...300, step: 5) {
                        HStack {
                            Text("Thời gian")
                            Spacer()
                            Text("\(customMinutes) phút")
                                .monospacedDigit()
                                .fontWeight(.semibold)
                                .foregroundStyle(.orange)
                        }
                    }

                    Button {
                        sleepTimer.startCountdown(minutes: customMinutes)
                        dismiss()
                    } label: {
                        HStack {
                            Spacer()
                            Label("Bắt đầu hẹn giờ (\(customMinutes) phút)", systemImage: "timer")
                                .fontWeight(.semibold)
                            Spacer()
                        }
                    }
                    .tint(.orange)
                }

                Section {
                    Picker("Khi hết giờ", selection: Binding(
                        get: { settings.sleepTimerEndAction },
                        set: { settings.sleepTimerEndAction = $0 }
                    )) {
                        ForEach(SleepTimerEndAction.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }

                    Toggle(isOn: $settings.sleepTimerFadeOutAudio) {
                        Label("Giảm dần âm lượng 5 giây cuối", systemImage: "speaker.wave.2")
                    }
                    .tint(.orange)
                } header: {
                    Text("Tùy chọn khi tắt")
                } footer: {
                    Text(settings.sleepTimerEndAction.subtitle)
                }
            }
            #if os(macOS)
            .formStyle(.grouped)
            #endif
            .navigationTitle("Hẹn giờ tắt ứng dụng")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Xong") {
                        dismiss()
                    }
                }
            }
        }
    }

    private var activeTimerSection: some View {
        Section {
            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "moon.zzz.fill")
                        .font(.title2)
                        .foregroundStyle(.orange)
                    Text(sleepTimer.statusDescription)
                        .font(.title3.monospacedDigit().weight(.bold))
                }
                .frame(maxWidth: .infinity)

                HStack(spacing: 10) {
                    if !sleepTimer.isEndOfVideoMode {
                        Button {
                            sleepTimer.addMinutes(5)
                        } label: {
                            Text("+5 phút")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(.orange)
                    }

                    Button(role: .destructive) {
                        sleepTimer.cancel()
                        dismiss()
                    } label: {
                        Text("Hủy hẹn giờ")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                }
            }
            .padding(.vertical, 6)
        } header: {
            Text("Đang hẹn giờ")
        }
    }
}
