import SwiftUI

public struct ReviewView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showingBack = false
    @State private var selectedView = ReviewViewMode.due
    @State private var showingNewCard = false
    @State private var showingDeckEditor = false

    public init() {}

    public var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Picker("表示", selection: $selectedView) {
                    ForEach(ReviewViewMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                switch selectedView {
                case .due:
                    DueReviewPanel(showingBack: $showingBack)
                case .all:
                    CardBrowserView()
                case .stats:
                    ReviewStatsView()
                case .history:
                    ReviewHistoryView()
                case .transfer:
                    CardTransferView()
                }
            }
            .navigationTitle("Review")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showingNewCard = true
                    } label: {
                        Label("カード追加", systemImage: "plus.rectangle.on.rectangle")
                    }
                }
                ToolbarItem(placement: .secondaryAction) {
                    Button {
                        showingDeckEditor = true
                    } label: {
                        Label("デッキ", systemImage: "tray.2")
                    }
                }
            }
            .sheet(isPresented: $showingNewCard) {
                ManualCardEditorView()
            }
            .sheet(isPresented: $showingDeckEditor) {
                DeckEditorView()
            }
        }
    }
}

private enum ReviewViewMode: String, CaseIterable, Identifiable {
    case due
    case all
    case stats
    case history
    case transfer

    var id: String { rawValue }

    var title: String {
        switch self {
        case .due: "復習"
        case .all: "全カード"
        case .stats: "統計"
        case .history: "履歴"
        case .transfer: "入出力"
        }
    }
}

struct DueReviewPanel: View {
    @EnvironmentObject private var store: AppStore
    @Binding var showingBack: Bool
    var language: Language? = nil
    var vocabularyOnly = false
    @State private var typed = ""

    init(showingBack: Binding<Bool>, language: Language? = nil, vocabularyOnly: Bool = false) {
        _showingBack = showingBack
        self.language = language
        self.vocabularyOnly = vocabularyOnly
    }

    private var current: Card? {
        store.dueCards.first { card in
            (language == nil || card.language == language) &&
            (!vocabularyOnly || store.vocabularyService.mode(of: card) != nil)
        }
    }

    var body: some View {
        if let card = current {
            VStack(spacing: 16) {
                VStack(spacing: 8) {
                    Text(store.deckName(for: card.deckID))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    let mode = store.vocabularyService.mode(of: card)
                    if mode == .listening && !showingBack {
                        VStack(spacing: 12) {
                            Text("音声を聞いて意味を思い出す")
                            SpeechButton(text: card.front, language: card.language)
                        }
                        .frame(maxWidth: .infinity, minHeight: 180)
                    } else {
                        Text(showingBack ? card.back : card.front)
                            .font(.title2.bold())
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: 180)
                            .padding()
                            .background(.regularMaterial)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    if mode == .production || mode == .inflection {
                        TextField("自力で記述（任意）", text: $typed)
                            .textFieldStyle(.roundedBorder)
                            .disabled(showingBack)
                        if showingBack && !typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            let same = typed.precomposedStringWithCanonicalMapping.trimmingCharacters(in: .whitespacesAndNewlines) ==
                                card.back.precomposedStringWithCanonicalMapping.trimmingCharacters(in: .whitespacesAndNewlines)
                            Text(same ? "登録解答と一致" : "登録解答と異なります。別解も考慮して自己評価してください。")
                                .font(.caption)
                        }
                    }
                    if showingBack && (mode == .recognition || mode == .listening) {
                        SpeechButton(text: card.front, language: card.language)
                    }
                    if let mode {
                        Text("練習：\(mode.title)").font(.caption).foregroundStyle(.secondary)
                    }
                    let visibleTags = card.tags.filter { !$0.hasPrefix("vocab:") && !$0.hasPrefix("vocab-mode:") }
                    if !visibleTags.isEmpty {
                        Text(visibleTags.joined(separator: "  #"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if showingBack {
                    Text("答えを見る前に、どの程度思い出せましたか？")
                        .font(.subheadline)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 125))]) {
                        ForEach(ReviewRating.allCases) { rating in
                            Button {
                                store.review(card: card, rating: rating)
                                showingBack = false
                                typed = ""
                            } label: {
                                VStack(spacing: 4) {
                                    Text(rating.studyLabel).font(.subheadline.bold())
                                    Text(rating.studyExplanation).font(.caption)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                } else {
                    Button {
                        showingBack = true
                    } label: {
                        Label("答えを見る", systemImage: "eye")
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding()
            .onChange(of: card.id) { _, _ in
                showingBack = false
                typed = ""
            }
        } else {
            ContentUnavailableView(
                "復習はありません",
                systemImage: "checkmark.circle",
                description: Text("今の条件で練習できるカードはありません。新しい単語はVocabで学び、登録済みカードはReviewの「全カード」で確認できます。日次上限や他言語の復習も確認してください。")
            )
        }
    }
}

private struct CardBrowserView: View {
    @EnvironmentObject private var store: AppStore
    @State private var searchText = ""
    @State private var selectedDeckID: UUID?
    @State private var selectedTag: String?
    @State private var selectedLanguage: Language?
    @State private var selectedState: CardStudyState?
    @State private var sortOrder: CardSortOrder = .dueSoonest
    @State private var editingCard: Card?

    private var cards: [Card] {
        store.filteredCards(query: CardSearchQuery(
            text: searchText,
            deckID: selectedDeckID,
            tag: selectedTag,
            language: selectedLanguage,
            state: selectedState,
            sortOrder: sortOrder
        ))
    }

    var body: some View {
        List {
            Section {
                TextField("検索", text: $searchText)
                Picker("デッキ", selection: $selectedDeckID) {
                    Text("すべて").tag(UUID?.none)
                    ForEach(store.decks) { deck in
                        Text(deck.name).tag(UUID?.some(deck.id))
                    }
                }
                Picker("タグ", selection: $selectedTag) {
                    Text("すべて").tag(String?.none)
                    ForEach(store.allTags, id: \.self) { tag in
                        Text(tag).tag(String?.some(tag))
                    }
                }
                Picker("言語", selection: $selectedLanguage) {
                    Text("すべて").tag(Language?.none)
                    ForEach(Language.allCases) { language in
                        Text(language.displayNameJa).tag(Language?.some(language))
                    }
                }
                Picker("状態", selection: $selectedState) {
                    Text("すべて").tag(CardStudyState?.none)
                    ForEach(CardStudyState.allCases) { state in
                        Text(state.titleJa).tag(CardStudyState?.some(state))
                    }
                }
                Picker("並び順", selection: $sortOrder) {
                    ForEach(CardSortOrder.allCases) { order in
                        Text(order.titleJa).tag(order)
                    }
                }
            }

            Section("\(cards.count)枚") {
                ForEach(cards) { card in
                    Button {
                        editingCard = card
                    } label: {
                        CardRow(card: card, deckName: store.deckName(for: card.deckID))
                    }
                    .buttonStyle(.plain)
                }
                .onDelete { offsets in
                    let ids = Set(offsets.map { cards[$0].id })
                    store.deleteCards(withIDs: ids)
                }
            }
        }
        .cardListEditToolbar()
        .sheet(item: $editingCard) { card in
            ManualCardEditorView(editingCard: card)
        }
    }
}

private struct CardRow: View {
    var card: Card
    var deckName: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(card.front)
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                Text(card.language.displayNameJa)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text(card.back)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            HStack {
                Label(deckName, systemImage: "tray")
                Text(card.state.titleJa)
                Text(card.kind.titleJa)
                if !card.tags.isEmpty {
                    Text(card.tags.map { "#\($0)" }.joined(separator: " "))
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}

private struct ManualCardEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: AppStore
    var editingCard: Card?

    @State private var front = ""
    @State private var back = ""
    @State private var tags = ""
    @State private var mediaFileName = ""
    @State private var mediaKind = MediaKind.audio
    @State private var language = Language.german
    @State private var deckID: UUID?
    @State private var kind = CardKind.basic

    var body: some View {
        NavigationStack {
            Form {
                Section("内容") {
                    TextField("表面", text: $front, axis: .vertical)
                    TextField("裏面", text: $back, axis: .vertical)
                    Picker("カードタイプ", selection: $kind) {
                        ForEach(CardKind.allCases) { kind in
                            Text(kind.titleJa).tag(kind)
                        }
                    }
                    TextField("タグ", text: $tags)
                }

                Section("分類") {
                    Picker("言語", selection: $language) {
                        ForEach(Language.allCases) { language in
                            Text(language.displayNameJa).tag(language)
                        }
                    }
                    Picker("デッキ", selection: $deckID) {
                        ForEach(store.decks) { deck in
                            Text(deck.name).tag(UUID?.some(deck.id))
                        }
                    }
                }

                Section("メディア") {
                    Picker("種類", selection: $mediaKind) {
                        ForEach(MediaKind.allCases) { kind in
                            Text(kind.rawValue.capitalized).tag(kind)
                        }
                    }
                    TextField("ファイル名", text: $mediaFileName)
                }
            }
            .navigationTitle(editingCard == nil ? "カード追加" : "カード編集")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        save()
                        dismiss()
                    }
                    .disabled(front.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                guard let editingCard else {
                    deckID = store.defaultDeckID
                    return
                }
                front = editingCard.front
                back = editingCard.back
                tags = editingCard.tags.joined(separator: " ")
                language = editingCard.language
                deckID = editingCard.deckID ?? store.defaultDeckID
                kind = editingCard.kind
                mediaFileName = editingCard.media.first?.fileName ?? ""
                mediaKind = editingCard.media.first?.kind ?? .audio
            }
        }
    }

    private func save() {
        let media = mediaFileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? []
            : [MediaAttachment(fileName: mediaFileName, kind: mediaKind)]
        if var editingCard {
            editingCard.front = front
            editingCard.back = back
            editingCard.language = language
            editingCard.deckID = deckID
            editingCard.kind = kind
            editingCard.tags = store.cardFactory.normalizedTags([tags])
            editingCard.media = media
            store.updateCard(editingCard)
        } else {
            store.createManualCards(
                language: language,
                front: front,
                back: back,
                deckID: deckID,
                tags: [tags],
                kind: kind,
                media: media
            )
        }
    }
}

private struct DeckEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: AppStore
    @State private var newDeckName = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("新規デッキ") {
                    HStack {
                        TextField("名前", text: $newDeckName)
                        Button {
                            store.createDeck(named: newDeckName)
                            newDeckName = ""
                        } label: {
                            Image(systemName: "plus")
                        }
                        .disabled(newDeckName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                Section("デッキ") {
                    ForEach($store.decks) { $deck in
                        VStack(alignment: .leading) {
                            TextField("名前", text: $deck.name)
                            Stepper("新規 \(deck.dailyNewLimit)枚/日", value: $deck.dailyNewLimit, in: 0...500)
                            Stepper("復習 \(deck.dailyReviewLimit)枚/日", value: $deck.dailyReviewLimit, in: 0...1000)
                        }
                    }
                }
            }
            .navigationTitle("デッキ")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完了") { dismiss() }
                }
            }
        }
    }
}

private struct ReviewStatsView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        let stats = store.reviewStats
        List {
            Section("カード") {
                LabeledContent("合計", value: "\(stats.totalCards)")
                LabeledContent("新規", value: "\(stats.newCards)")
                LabeledContent("学習中", value: "\(stats.learningCards)")
                LabeledContent("復習", value: "\(stats.reviewCards)")
                LabeledContent("期限到来", value: "\(stats.dueCards)")
            }

            Section("レビュー") {
                LabeledContent("回数", value: "\(stats.totalReviews)")
                LabeledContent("正答率", value: "\(Int(stats.correctRate * 100))%")
            }
        }
    }
}

private struct ReviewHistoryView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        List {
            ForEach(store.reviewLogs.sorted(by: { $0.reviewedAt > $1.reviewedAt })) { log in
                let card = store.cards.first { $0.id == log.cardID }
                VStack(alignment: .leading, spacing: 4) {
                    Text(card?.front ?? "削除済みカード")
                        .font(.headline)
                    Text("\(log.rating.rawValue.capitalized)  \(log.previousIntervalDays)日 -> \(log.newIntervalDays)日")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(log.reviewedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct CardTransferView: View {
    @EnvironmentObject private var store: AppStore
    @State private var text = ""
    @State private var message = ""
    @State private var format = TransferFormat.csv

    var body: some View {
        Form {
            Section {
                Picker("形式", selection: $format) {
                    ForEach(TransferFormat.allCases) { format in
                        Text(format.title).tag(format)
                    }
                }
                .pickerStyle(.segmented)
                HStack {
                    Button {
                        switch format {
                        case .csv:
                            text = store.exportCardsCSV()
                        case .json:
                            text = (try? store.exportCardsJSON()) ?? "[]"
                        }
                    } label: {
                        Label("エクスポート", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        let count: Int
                        switch format {
                        case .csv:
                            count = store.importCardsCSV(text)
                        case .json:
                            count = (try? store.importCardsJSON(text)) ?? 0
                        }
                        message = "\(count)枚を取り込みました"
                    } label: {
                        Label("インポート", systemImage: "square.and.arrow.down")
                    }
                }
            }
            Section("データ") {
                TextEditor(text: $text)
                    .font(.system(.body, design: .monospaced))
                    .frame(minHeight: 260)
                if !message.isEmpty {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

private enum TransferFormat: String, CaseIterable, Identifiable {
    case csv
    case json

    var id: String { rawValue }
    var title: String { rawValue.uppercased() }
}

private extension View {
    @ViewBuilder
    func cardListEditToolbar() -> some View {
        #if os(iOS)
        self.toolbar {
            EditButton()
        }
        #else
        self
        #endif
    }
}

extension ReviewRating {
    var studyLabel: String {
        switch self {
        case .again: "Again・忘れた"
        case .hard: "Hard・難しい"
        case .good: "Good・正解"
        case .easy: "Easy・簡単"
        }
    }

    var studyExplanation: String {
        switch self {
        case .again: "誤答・思い出せない"
        case .hard: "正しいが苦労した"
        case .good: "自力で思い出せた"
        case .easy: "すぐ正確に答えた"
        }
    }
}
