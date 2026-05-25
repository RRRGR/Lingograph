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
                    LabeledContent("Cards", value: "\(store.cards.count)")
                    LabeledContent("Attempts", value: "\(store.attempts.count)")
                    LabeledContent("Review Logs", value: "\(store.reviewLogs.count)")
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
            .contentShape(Rectangle())
            .onTapGesture {
                isAPIKeyEditorFocused = false
            }
            .navigationTitle("Settings")
        }
    }
}
