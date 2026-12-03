import SwiftUI

public struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @FocusState private var isAPIKeyEditorFocused: Bool
    @State private var isShowingKey = false

    public init() {}

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    if isShowingKey {
                        TextEditor(text: $store.geminiAPIKeysText)
                            .frame(minHeight: 120)
                            .autocorrectionDisabled()
                            .focused($isAPIKeyEditorFocused)
                    } else {
                        TextEditor(text: $store.geminiAPIKeysText)
                            .frame(minHeight: 120)
                            .autocorrectionDisabled()
                            .privacySensitive()
                            .focused($isAPIKeyEditorFocused)
                    }

                    Toggle("キーを表示", isOn: $isShowingKey)

                    Text("1行に1つずつ保存します。上から順に試し、失敗したら次のキーへ切り替えます。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    Button {
                        isAPIKeyEditorFocused = false
                        store.saveGeminiAPIKey()
                    } label: {
                        Label("保存", systemImage: "key")
                    }

                    if let message = store.settingsMessage {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Gemini API")
                }

                Section("学習データ") {
                    LabeledContent("Courses", value: "\(store.courses.count)")
                    LabeledContent("Decks", value: "\(store.decks.count)")
                    LabeledContent("Cards", value: "\(store.cards.count)")
                    LabeledContent("Attempts", value: "\(store.attempts.count)")
                    LabeledContent("Review Logs", value: "\(store.reviewLogs.count)")
                }

                Section("復習設定") {
                    Stepper("新規カード \(store.studyOptions.dailyNewLimit)枚/日", value: $store.studyOptions.dailyNewLimit, in: 0...500)
                    Stepper("復習 \(store.studyOptions.dailyReviewLimit)枚/日", value: $store.studyOptions.dailyReviewLimit, in: 0...1000)
                    Stepper("Again \(store.studyOptions.learningAgainMinutes)分後", value: $store.studyOptions.learningAgainMinutes, in: 1...120)
                    Stepper("再学習 Again \(store.studyOptions.relearningAgainMinutes)分後", value: $store.studyOptions.relearningAgainMinutes, in: 1...120)
                }

                Section {
                    ServerSyncSettingsSection()
                } header: {
                    Text("サーバー同期")
                }
            }
            #if os(iOS)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完了") {
                        isAPIKeyEditorFocused = false
                    }
                }
            }
            .navigationTitle("Settings")
        }
    }
}

private struct ServerSyncSettingsSection: View {
    @EnvironmentObject private var store: AppStore
    @State private var isShowingSaveAlert = false
    @State private var saveAlertTitle = ""
    @State private var saveAlertMessage = ""

    var body: some View {
        Toggle("自前サーバーで同期", isOn: $store.syncMetadata.isEnabled)

        TextField("サーバーURL", text: $store.syncServerURLText)
            .autocorrectionDisabled()

        SecureField("同期トークン", text: $store.syncAuthTokenText)
            .autocorrectionDisabled()

        Button {
            saveSettings()
        } label: {
            Label("同期設定を保存", systemImage: "server.rack")
        }
        .buttonStyle(.borderedProminent)
        .alert(saveAlertTitle, isPresented: $isShowingSaveAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveAlertMessage)
        }

        Button {
            saveSettings(thenSynchronize: true)
        } label: {
            Label(store.isSyncing ? "同期中" : "今すぐ同期", systemImage: "arrow.triangle.2.circlepath")
        }
        .disabled(store.isSyncing)

        if let lastSyncedAt = store.syncMetadata.lastSyncedAt {
            LabeledContent("最終同期", value: lastSyncedAt.formatted(date: .abbreviated, time: .shortened))
        }

        if let message = store.syncStatusMessage ?? store.syncMetadata.lastErrorMessage {
            Label(message, systemImage: statusIcon(for: message))
                .font(.footnote)
                .foregroundStyle(statusColor(for: message))
        }

    }

    private func saveSettings(thenSynchronize: Bool = false) {
        let didSave = store.saveSyncSettings()
        saveAlertTitle = didSave ? "同期設定を保存しました" : "同期設定を保存できませんでした"
        saveAlertMessage = didSave
            ? "次回起動時にもこの設定が読み込まれます。"
            : (store.syncStatusMessage ?? "保存中に不明なエラーが発生しました。")
        isShowingSaveAlert = true

        guard didSave, thenSynchronize else { return }
        Task { await store.synchronizeNow() }
    }

    private func statusIcon(for message: String) -> String {
        if message.contains("失敗") { return "exclamationmark.triangle.fill" }
        if message.contains("保存しました") { return "checkmark.circle.fill" }
        return "info.circle"
    }

    private func statusColor(for message: String) -> Color {
        if message.contains("失敗") { return .red }
        if message.contains("保存しました") { return .green }
        return .secondary
    }
}
