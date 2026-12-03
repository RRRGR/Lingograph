import SwiftUI

public struct ChatView: View {
    @EnvironmentObject private var store: AppStore
    @FocusState private var isInputFocused: Bool
    @State private var input = ""
    @State private var preferredLanguage: Language?
    @State private var targetLanguage: Language?
    @State private var explanationLanguage: ChatExplanationLanguage = .japanese
    @State private var result: ChatLookupResult?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var cardCreationMessage: String?
    @State private var selectedDraftIDs: Set<UUID> = []
    @State private var createdDraftIDs: Set<UUID> = []
    @State private var selectedDeckID: UUID?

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
                        Group {
                            if isLoading {
                                ProgressView()
                                    .controlSize(.small)
                                    .tint(.white)
                            } else {
                                Image(systemName: "paperplane.fill")
                            }
                        }
                        .frame(width: 18, height: 18)
                    }
                    .accessibilityLabel(isLoading ? "検索中" : "送信")
                    .buttonStyle(.borderedProminent)
                    .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isLoading)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12)], spacing: 8) {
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
                        Text("翻訳先言語")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Picker("翻訳先言語", selection: $targetLanguage) {
                            Text("自動").tag(Language?.none)
                            ForEach(Language.allCases) { language in
                                Text(language.displayNameJa)
                                    .tag(Language?.some(language))
                                    .disabled(language == preferredLanguage)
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
                .onChange(of: preferredLanguage) { _, inputLanguage in
                    if targetLanguage == inputLanguage {
                        targetLanguage = nil
                    }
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
                        decks: store.decks,
                        selectedDeckID: $selectedDeckID,
                        selectedDraftIDs: $selectedDraftIDs,
                        createdDraftIDs: $createdDraftIDs
                    ) { selectedDrafts, deckID in
                        let cards = store.createCards(from: selectedDrafts, source: .chat(query: result.input), deckID: deckID)
                        let deckName = store.deckName(for: deckID)
                        cardCreationMessage = "\(deckName)に\(cards.count)件のカードを作成しました。現在のカード数: \(store.cards.count)件"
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
        guard !isLoading else { return }
        isInputFocused = false
        isLoading = true
        errorMessage = nil
        cardCreationMessage = nil
        defer { isLoading = false }
        do {
            let lookupResult = try await store.lookupChat(
                input,
                preferredLanguage: preferredLanguage,
                targetLanguage: targetLanguage,
                explanationLanguage: explanationLanguage
            )
            result = lookupResult
            selectedDeckID = initialDeckID(for: lookupResult)
            selectedDraftIDs = Set(lookupResult.cardCandidates.map(\.id))
            createdDraftIDs = []
        } catch {
            errorMessage = "検索に失敗しました: \(error.localizedDescription)"
        }
    }

    private func initialDeckID(for lookupResult: ChatLookupResult) -> UUID? {
        let candidateLanguages = Set(lookupResult.cardCandidates.map(\.language))
        if candidateLanguages.count == 1, let language = candidateLanguages.first {
            return store.unknownVocabularyDeckID(for: language)
        }
        if lookupResult.detectedLanguage != .japanese {
            return store.unknownVocabularyDeckID(for: lookupResult.detectedLanguage)
        }
        return store.defaultDeckID
    }
}

public struct ChatResultView: View {
    public var result: ChatLookupResult
    public var decks: [Deck]
    @Binding public var selectedDeckID: UUID?
    @Binding public var selectedDraftIDs: Set<UUID>
    @Binding public var createdDraftIDs: Set<UUID>
    public var createCards: ([CardDraft], UUID?) -> Void

    public init(
        result: ChatLookupResult,
        decks: [Deck],
        selectedDeckID: Binding<UUID?>,
        selectedDraftIDs: Binding<Set<UUID>>,
        createdDraftIDs: Binding<Set<UUID>>,
        createCards: @escaping ([CardDraft], UUID?) -> Void
    ) {
        self.result = result
        self.decks = decks
        self._selectedDeckID = selectedDeckID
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
                Picker("保存先デッキ", selection: $selectedDeckID) {
                    ForEach(decks) { deck in
                        Text(deck.name).tag(UUID?.some(deck.id))
                    }
                }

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
                    createCards(drafts, selectedDeckID)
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
