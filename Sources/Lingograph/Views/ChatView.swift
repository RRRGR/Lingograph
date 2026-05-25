import SwiftUI

public struct ChatView: View {
    @EnvironmentObject private var store: AppStore
    @FocusState private var isInputFocused: Bool
    @State private var input = ""
    @State private var preferredLanguage: Language?
    @State private var explanationLanguage: ChatExplanationLanguage = .japanese
    @State private var result: ChatLookupResult?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var cardCreationMessage: String?
    @State private var selectedDraftIDs: Set<UUID> = []
    @State private var createdDraftIDs: Set<UUID> = []

    public init() {}

    public var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                HStack {
                    TextField("単語や文章を入力", text: $input)
                        .textFieldStyle(.roundedBorder)
                        .focused($isInputFocused)
                        .submitLabel(.search)
                        .onSubmit {
                            Task { await lookup() }
                        }
                    Button {
                        isInputFocused = false
                        Task { await lookup() }
                    } label: {
                        Image(systemName: "paperplane.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isLoading)
                }

                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("入力言語")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Picker("入力言語", selection: $preferredLanguage) {
                            Text("自動").tag(Language?.none)
                            ForEach(Language.allCases) { language in
                                Text(language.displayNameJa).tag(Language?.some(language))
                            }
                        }
                        .pickerStyle(.menu)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("解説言語")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Picker("解説言語", selection: $explanationLanguage) {
                            ForEach(ChatExplanationLanguage.allCases) { language in
                                Text(language.displayNameJa).tag(language)
                            }
                        }
                        .pickerStyle(.menu)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }

                if let cardCreationMessage {
                    Label(cardCreationMessage, systemImage: "checkmark.circle")
                        .font(.footnote)
                        .foregroundStyle(.green)
                }

                if let result {
                    ChatResultView(
                        result: result,
                        selectedDraftIDs: $selectedDraftIDs,
                        createdDraftIDs: $createdDraftIDs
                    ) { selectedDrafts in
                        let cards = store.createCards(from: selectedDrafts, source: .chat(query: result.input))
                        cardCreationMessage = "\(cards.count)件のカードを作成しました。現在のカード数: \(store.cards.count)件"
                    }
                } else {
                    Spacer()
                    ContentUnavailableView("Chat", systemImage: "message", description: Text("調べたい語句を入力してください。"))
                    Spacer()
                }
            }
            .padding()
            #if os(iOS)
            .scrollDismissesKeyboard(.interactively)
            #endif
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完了") {
                        isInputFocused = false
                    }
                }
            }
            .navigationTitle("Chat")
        }
    }

    private func lookup() async {
        isInputFocused = false
        isLoading = true
        errorMessage = nil
        cardCreationMessage = nil
        defer { isLoading = false }
        do {
            result = try await store.lookupChat(
                input,
                preferredLanguage: preferredLanguage,
                explanationLanguage: explanationLanguage
            )
            selectedDraftIDs = Set(result?.cardCandidates.map(\.id) ?? [])
            createdDraftIDs = []
        } catch {
            errorMessage = "検索に失敗しました: \(error.localizedDescription)"
        }
    }
}

public struct ChatResultView: View {
    public var result: ChatLookupResult
    @Binding public var selectedDraftIDs: Set<UUID>
    @Binding public var createdDraftIDs: Set<UUID>
    public var createCards: ([CardDraft]) -> Void

    public init(
        result: ChatLookupResult,
        selectedDraftIDs: Binding<Set<UUID>>,
        createdDraftIDs: Binding<Set<UUID>>,
        createCards: @escaping ([CardDraft]) -> Void
    ) {
        self.result = result
        self._selectedDraftIDs = selectedDraftIDs
        self._createdDraftIDs = createdDraftIDs
        self.createCards = createCards
    }

    private var selectedUncreatedDrafts: [CardDraft] {
        result.cardCandidates.filter {
            selectedDraftIDs.contains($0.id) && !createdDraftIDs.contains($0.id)
        }
    }

    public var body: some View {
        List {
            Section(result.input) {
                LabeledContent("推定言語", value: result.detectedLanguage.displayNameJa)
                LabeledContent("解説言語", value: result.explanationLanguage.displayNameJa)
                LabeledContent("意味", value: result.meaning)
                LabeledContent("訳", value: result.translation)
                LabeledContent("ニュアンス", value: result.nuance)
            }

            Section("例文") {
                Text(result.example)
                Text(result.exampleTranslation)
                    .foregroundStyle(.secondary)
            }

            Section("カード候補") {
                ForEach(result.cardCandidates) { draft in
                    Toggle(isOn: Binding(
                        get: { selectedDraftIDs.contains(draft.id) },
                        set: { isSelected in
                            if isSelected {
                                selectedDraftIDs.insert(draft.id)
                            } else {
                                selectedDraftIDs.remove(draft.id)
                            }
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(draft.front)
                                .font(.headline)
                            Text(draft.back)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            if createdDraftIDs.contains(draft.id) {
                                Label("作成済み", systemImage: "checkmark.circle")
                                    .font(.caption)
                                    .foregroundStyle(.green)
                            }
                        }
                    }
                }

                Button {
                    let drafts = selectedUncreatedDrafts
                    guard !drafts.isEmpty else { return }
                    createCards(drafts)
                    createdDraftIDs.formUnion(drafts.map(\.id))
                    selectedDraftIDs.subtract(drafts.map(\.id))
                } label: {
                    Label("\(selectedUncreatedDrafts.count)件をカード化", systemImage: "plus.rectangle.on.rectangle")
                }
                .buttonStyle(.borderedProminent)
                .disabled(selectedUncreatedDrafts.isEmpty)
            }
        }
        .onChange(of: result.cardCandidates) { _, candidates in
            selectedDraftIDs = Set(candidates.map(\.id))
            createdDraftIDs = []
        }
        #if os(iOS)
        .listStyle(.insetGrouped)
        #else
        .listStyle(.automatic)
        #endif
    }
}
