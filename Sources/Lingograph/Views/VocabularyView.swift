import SwiftUI

public struct VocabularyView: View {
    @EnvironmentObject private var store: AppStore
    @State private var language: Language
    @State private var level: CEFRLevel = .a1
    @State private var search = ""
    @State private var onlyUnseen = false
    @State private var message = ""

    private let embedded: Bool

    public init(initialLanguage: Language = .german, embedded: Bool = false) {
        _language = State(initialValue: initialLanguage)
        self.embedded = embedded
    }

    private var core: [CoreWord] {
        store.vocabularyCatalog.entries.filter { $0.language == language && $0.level.sortIndex <= level.sortIndex }
    }

    private func state(_ word: CoreWord) -> VocabularyStudyState {
        store.vocabularyService.status(store.vocabularyService.cards(for: word, in: store.cards), logs: store.reviewLogs)
    }

    private var shownWords: [CoreWord] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return core.filter { word in
            (!onlyUnseen || state(word) == .unseen) &&
            (query.isEmpty || word.lemma.localizedCaseInsensitiveContains(query) ||
             word.meaningJa.localizedCaseInsensitiveContains(query) ||
             (word.reading?.localizedCaseInsensitiveContains(query) ?? false) ||
             word.forms.contains { $0.display.localizedCaseInsensitiveContains(query) })
        }.sorted { a,b in
            if a.level != b.level { return a.level.sortIndex < b.level.sortIndex }
            let ar = store.vocabularyCatalog.ranks[a.id]?.rank ?? Int.max
            let br = store.vocabularyCatalog.ranks[b.id]?.rank ?? Int.max
            return ar == br ? a.editorialOrder < b.editorialOrder : ar < br
        }
    }

    public var body: some View {
        if embedded { content } else { NavigationStack { content } }
    }

    private var content: some View {
            List {
                if let error = store.vocabularyLoadError {
                    Section("語彙データの読み込みエラー") { Text(error).font(.caption).foregroundStyle(.red) }
                }
                Section {
                    Picker("学習言語", selection: $language) {
                        ForEach(Language.courseLanguages) { Text($0.displayNameJa).tag($0) }
                    }
                    Picker("累積範囲", selection: $level) {
                        ForEach([CEFRLevel.a0, .a1, .a2, .b1, .b2]) { Text($0.displayName + "まで").tag($0) }
                    }
                    let retained = core.filter { state($0) == .retained }.count
                    let learning = core.filter { state($0) == .learning }.count
                    let due = core.filter { state($0) == .due }.count
                    HStack {
                        metric("定着目安", retained)
                        Spacer()
                        metric("学習中", learning)
                        Spacer()
                        metric("要復習", due)
                    }
                    ProgressView(value: Double(retained), total: Double(max(1, core.count)))
                    Text("定着目安 \(retained)/\(core.count) 項目（意味カードの間隔・最終評価による目安）")
                        .font(.caption)
                    Text("独自編集の試作版。各言語50項目、レベルは暫定。頻度は字幕の語形順位で、CEFRの認定ではありません。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("今日の単語学習") {
                    let due = store.dueCards.filter { $0.language == language && store.vocabularyService.mode(of: $0) != nil }.count
                    NavigationLink {
                        VocabularyReviewView(language: language)
                    } label: {
                        Label("復習・新規カード \(due)枚", systemImage: "rectangle.stack")
                    }
                    let suggestions = store.vocabularySuggestions(language: language, level: level)
                    Button {
                        let added = store.enrollVocabulary(suggestions)
                        message = "\(added)枚のカードを追加しました（既存カードは維持）"
                    } label: {
                        Label("推奨の新規語彙 \(suggestions.count)項目を追加", systemImage: "plus.circle")
                    }
                    .disabled(suggestions.isEmpty)
                    if !suggestions.isEmpty {
                        Text(suggestions.map(\.lemma).joined(separator: " · "))
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text("新規候補がないか、復習・新規カードの上限に達しています。先に復習してください。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if !message.isEmpty { Text(message).font(.caption) }
                    if let lesson = store.nextVocabularyLesson(language: language) {
                        NavigationLink {
                            LessonVocabularyView(lesson: lesson)
                        } label: {
                            VStack(alignment: .leading) {
                                Text("次の課の語彙を予習")
                                Text(lesson.titleJa).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section("標準語彙帳") {
                    Toggle("未登録のみ", isOn: $onlyUnseen)
                    ForEach(shownWords) { word in
                        NavigationLink {
                            CoreWordDetail(word: word)
                        } label: {
                            VocabularyRow(word: word)
                        }
                    }
                    if shownWords.isEmpty {
                        Text("該当する語彙がありません。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Section("自分の単語帳") {
                    let personal = store.cards.filter { $0.language == language && store.vocabularyService.mode(of: $0) == nil && $0.deletedAt == nil }
                    Text("標準語彙に未連携の個人カード \(personal.count)枚")
                    Text("Reviewタブで既存カード・デッキを管理できます。")
                    Text("チャット・手動登録のカードは削除しません。綴りと中心義が一意に一致する場合のみ標準語彙に連携します。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("出典・編集品質") {
                    Link("字幕頻度：FrequencyWords（CC BY-SA 4.0）", destination: URL(string: "https://github.com/hermitdave/FrequencyWords")!)
                    Link("広東語の参考：Cifu（頻度未同梱）", destination: URL(string: "https://github.com/gwinterstein/Cifu")!)
                    Text("字幕頻度データは OpenSubtitles 2018 由来。独自例文・訳はAI編集草稿で母語話者校閲前です。")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("単語学習")
            .searchable(text: $search, prompt: "見出し語・読み・日本語訳")
            .onChange(of: language) { _, _ in message = "" }
            .onChange(of: level) { _, _ in message = "" }
    }

    private func metric(_ title: String, _ count: Int) -> some View {
        VStack(alignment: .leading) {
            Text("\(count)").font(.title2.bold())
            Text(title).font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct VocabularyRow: View {
    @EnvironmentObject private var store: AppStore
    let word: CoreWord
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(word.lemma).font(.headline)
                if let reading = word.reading { Text(reading).font(.caption.monospaced()) }
                Text(word.meaningJa).font(.subheadline)
                Text(word.level.displayName + (word.origin == "lesson" ? " · 教材語彙" : " · 標準語彙"))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(store.vocabularyService.status(store.vocabularyService.cards(for: word, in: store.cards), logs: store.reviewLogs).title)
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct LessonVocabularyView: View {
    @EnvironmentObject private var store: AppStore
    let lesson: Lesson
    @State private var message = ""

    private var words: [CoreWord] { store.vocabularyService.lessonWords(lesson, catalog: store.vocabularyCatalog) }

    var body: some View {
        List {
            Section {
                Text(lesson.titleJa).font(.headline)
                Text("教材で使う語彙を、標準語彙と同じ復習システムに登録します。自動照合できない語義・語形は教材語彙として残します。")
                    .font(.caption).foregroundStyle(.secondary)
                let unseen = words.filter { store.vocabularyService.cards(for: $0, in: store.cards).isEmpty }
                Button("未登録から最大10項目を追加") {
                    let count = store.enrollVocabulary(Array(unseen.prefix(10)))
                    message = "\(count)枚追加しました"
                }.disabled(unseen.isEmpty)
                if !message.isEmpty { Text(message).font(.caption) }
                NavigationLink("単語を復習") { VocabularyReviewView(language: lesson.language) }
            }
            Section("この課の語彙") {
                ForEach(words) { word in
                    NavigationLink { CoreWordDetail(word: word) } label: { VocabularyRow(word: word) }
                }
            }
        }
        .navigationTitle("語彙の予習")
    }
}

struct CoreWordDetail: View {
    @EnvironmentObject private var store: AppStore
    let word: CoreWord
    @State private var message = ""

    var body: some View {
        List {
            Section {
                HStack {
                    Text(word.lemma).font(.largeTitle.bold())
                    Spacer()
                    SpeechButton(text: word.lemma, language: word.language)
                }
                if let reading = word.reading { Text(reading).font(.body.monospaced()) }
                Text(word.meaningJa).font(.title2)
                Text([word.level.displayName, word.partOfSpeech].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary)
                if let rank = store.vocabularyCatalog.ranks[word.id] {
                    Text("字幕頻度：\(rank.form) · \(rank.rank)位（語形）").font(.caption)
                } else {
                    Text("頻度順位未確認").font(.caption).foregroundStyle(.secondary)
                }
            }
            if !word.usageJa.isEmpty {
                Section("重要な語法") { Text(word.usageJa) }
            }
            if !word.example.isEmpty {
                Section("例文") {
                    HStack {
                        Text(word.example).textSelection(.enabled)
                        Spacer()
                        SpeechButton(text: word.example, language: word.language)
                    }
                    if let reading = word.exampleReading { Text(reading).font(.caption.monospaced()) }
                    Text(word.exampleTranslationJa).foregroundStyle(.secondary)
                }
            }
            if !word.forms.isEmpty {
                Section("主要な活用・語形") {
                    ForEach(word.forms) { form in
                        LabeledContent(form.features, value: form.display)
                    }
                }
            }
            Section("練習モード") {
                ForEach(VocabularyMode.allCases) { mode in
                    if mode != .inflection || !word.forms.isEmpty {
                        let cards = store.vocabularyService.cards(for: word, in: store.cards, mode: mode)
                        HStack {
                            VStack(alignment: .leading) {
                                Text(mode.title)
                                Text(store.vocabularyService.status(cards, logs: store.reviewLogs).title)
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("追加") {
                                let count = store.enrollVocabulary([word], mode: mode)
                                message = "\(count)枚追加しました。既存カードは維持されます。"
                            }.buttonStyle(.bordered).disabled(mode == .inflection ? cards.count >= word.forms.count : !cards.isEmpty)
                        }
                    }
                }
                if !message.isEmpty { Text(message).font(.caption) }
                NavigationLink("復習に進む") { VocabularyReviewView(language: word.language) }
                Text("各練習の履歴は別々に管理します。定着は21日以上の間隔・期限前・直近Good/Easyを目安とします。自己評価であり試験結果ではありません。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("編集情報") {
                Text(word.origin == "lesson" ? "既存教材の語彙・語形（校閲前）" : "Lingograph 独自編集草稿（母語話者校閲前）")
                Text("意味を理解する既知語形の自己申告は、教科書の読解画面で別途登録できます。")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .navigationTitle(word.lemma)
    }
}

struct VocabularyReviewView: View {
    let language: Language
    @State private var showingBack = false
    var body: some View {
        ScrollView {
            DueReviewPanel(showingBack: $showingBack, language: language, vocabularyOnly: true)
            Text("既存Reviewと共通の復習上限・スケジュールを使います。期限到来カードが他言語で上限に達している場合はReviewで先に復習してください。")
                .font(.caption).foregroundStyle(.secondary).padding()
        }
        .navigationTitle("単語の復習")
    }
}
