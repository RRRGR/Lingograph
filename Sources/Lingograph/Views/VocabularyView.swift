import SwiftUI

public struct VocabularyView: View {
    @EnvironmentObject private var store: AppStore
    @State private var language: Language
    @State private var level: CEFRLevel = .a1
    @State private var search = ""
    @State private var onlyUnseen = false
    @AppStorage("lingograph.vocabulary.guideSeen.v1") private var guideSeen = false
    @State private var showingGuide = false
    @State private var preview: VocabularyPreviewBatch?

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
                    Text("独自編集の草稿。選択中の言語は全レベル合計\(store.vocabularyCatalog.entries.filter { $0.language == language }.count)項目。レベルは暫定で、CEFRの認定ではありません。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("今日の単語学習") {
                    Text("復習 → 新しい単語 → 教材で使う、の順で進めましょう。")
                        .font(.subheadline).foregroundStyle(.secondary)
                    let due = store.dueCards.filter { $0.language == language && store.vocabularyService.mode(of: $0) != nil }.count
                    NavigationLink {
                        VocabularyReviewView(language: language)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Label("1. 復習を始める", systemImage: "rectangle.stack")
                                .font(.headline)
                            Text("今練習できるカード：\(due)枚（新規を含む）")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .disabled(due == 0)
                    let suggestions = store.vocabularySuggestions(language: language, level: level)
                    Button {
                        preview = VocabularyPreviewBatch(words: suggestions, language: language)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Label("2. 新しい単語を学ぶ", systemImage: "book")
                                .font(.headline)
                            Text("\(suggestions.count)項目 · 意味・音声・例文を確認してから練習")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .disabled(suggestions.isEmpty)
                    if suggestions.isEmpty {
                        Text("新規候補がないか、日次上限・復習の滞留により追加できません。復習を先に済ませるか、累積範囲・Review・設定を確認してください。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if let lesson = store.nextVocabularyLesson(language: language) {
                        NavigationLink {
                            LessonVocabularyView(lesson: lesson)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Label("3. 教材の単語を予習する", systemImage: "book.open")
                                    .font(.headline)
                                Text(lesson.level.displayName + " · " + lesson.titleJa)
                                    .font(.caption).foregroundStyle(.secondary)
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
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showingGuide = true } label: {
                        Label("使い方", systemImage: "questionmark.circle")
                    }
                }
            }
            .onAppear {
                if !guideSeen { showingGuide = true }
            }
            .sheet(isPresented: $showingGuide, onDismiss: { guideSeen = true }) {
                VocabularyGuideView()
            }
            .sheet(item: $preview) { batch in
                VocabularyPreviewView(batch: batch)
            }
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
    @State private var preview: VocabularyPreviewBatch?

    private var words: [CoreWord] { store.vocabularyService.lessonWords(lesson, catalog: store.vocabularyCatalog) }

    var body: some View {
        List {
            Section {
                Text(lesson.titleJa).font(.headline)
                Text("教材で使う語彙を、標準語彙と同じ復習システムに登録します。自動照合できない語義・語形は教材語彙として残します。")
                    .font(.caption).foregroundStyle(.secondary)
                let candidates = store.vocabularyService.previewCandidates(words, language: lesson.language,
                    cards: store.cards, logs: store.reviewLogs, options: store.studyOptions)
                Button("新しい単語を学ぶ（\(candidates.count)項目）") {
                    preview = VocabularyPreviewBatch(words: candidates, language: lesson.language)
                }.disabled(candidates.isEmpty)
                if candidates.isEmpty {
                    Text("未登録の語彙がないか、日次上限に達しています。先に復習してください。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                NavigationLink("単語を復習") { VocabularyReviewView(language: lesson.language) }
            }
            Section("この課の語彙") {
                ForEach(words) { word in
                    NavigationLink { CoreWordDetail(word: word) } label: { VocabularyRow(word: word) }
                }
            }
        }
        .navigationTitle("語彙の予習")
        .sheet(item: $preview) { batch in
            VocabularyPreviewView(batch: batch)
        }
    }
}

struct CoreWordDetail: View {
    @EnvironmentObject private var store: AppStore
    let word: CoreWord
    @State private var message = ""

    private func genderLabel(_ value: String) -> String {
        switch value {
        case "masculine": "男性 (der)"
        case "feminine": "女性 (die)"
        case "common": "共性 (en)"
        case "neuter": word.language == .german ? "中性 (das)" : "中性 (ett)"
        default: value
        }
    }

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
                if let gender = word.lexicalFeatures?["gender"] {
                    Text("文法上の性（編集草稿）：\(genderLabel(gender))")
                        .font(.caption).foregroundStyle(.secondary)
                }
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
                Text("まず「意味」を学び、必要に応じて記述・聞き取り・語形を追加します。追加した練習は復習に登場します。")
                    .font(.caption).foregroundStyle(.secondary)
                ForEach(VocabularyMode.allCases) { mode in
                    if mode != .inflection || !word.forms.isEmpty {
                        let cards = store.vocabularyService.cards(for: word, in: store.cards, mode: mode)
                        HStack {
                            VStack(alignment: .leading) {
                                Text(mode.title)
                                Text(mode.studyExplanation).font(.caption).foregroundStyle(.secondary)
                                Text(store.vocabularyService.status(cards, logs: store.reviewLogs).title)
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("学習に追加") {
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
                if let selection = word.selection {
                    Text("採用理由：\(selection.reasonJa)").font(.caption)
                    Text("追加バッチ：\(selection.batch)・頻度未照合・独立校閲前")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let review = word.editorialReview, review.status == "ai_editorial_screening" {
                    Text("AI編集確認：\(review.date)（中心義・例文・日本語訳）")
                        .font(.caption)
                    Text(review.noteJa).font(.caption).foregroundStyle(.secondary)
                    ForEach(Array(review.references.enumerated()), id: \.offset) { item in
                        if let url = URL(string: item.element.url), url.scheme == "https" {
                            Link(item.element.scope, destination: url)
                                .font(.caption)
                        }
                    }
                    Text("出典がある項目も、語彙全体・発音・レベルの独立校閲を保証しません。")
                        .font(.caption).foregroundStyle(.secondary)
                }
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


// The first-run guide is local to each device and can be reopened from the toolbar.
private struct VocabularyGuideView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("毎日の進め方") {
                    step("1. 復習する", "期限が来たカードを先に練習。答えを表示する前に、自力で思い出します。", "rectangle.stack")
                    step("2. 新しい単語を学ぶ", "おすすめの意味・発音・例文を一つずつ確認。最後に学習へ登録すると、意味のカードが作られます。途中で閉じても登録されません。", "book")
                    step("3. 教材で使う", "次の課の語彙を予習してからLessonsで解説・問題に取り組みます。", "book.open")
                }
                Section("4種類の練習") {
                    ForEach(VocabularyMode.allCases) { mode in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(mode.title).font(.headline)
                            Text(mode.studyExplanation).font(.subheadline)
                        }
                    }
                    Text("意味以外は単語詳細で必要なものだけ追加できます。語形がない語では語形練習は表示されません。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("復習の評価（答えを見た後）") {
                    ForEach(ReviewRating.allCases) { rating in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(rating.studyLabel).font(.headline)
                            Text(rating.studyExplanation).font(.subheadline)
                        }
                    }
                    Text("自己評価が次回の復習日を決めます。正答を見てから分かった場合はAgainを選びます。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("画面の違い・学習状況") {
                    step("Vocab", "標準語彙帳を検索し、新しい語彙を学びます。累積範囲は選択したレベル以下の語彙です。", "text.book.closed")
                    step("Review", "チャット・手動登録・教材由来を含む全カードの復習と管理。Vocabと同じ履歴・上限を使います。", "rectangle.stack")
                    Text("未登録：意味のカードがない／学習中：登録済み／要復習：期限到来／定着目安：直近GoodまたはEasy、間隔21日以上、期限前。定着目安は習得の保証ではありません。")
                        .font(.subheadline)
                    Text("今日の新規候補は最大10項目で、日次上限・他言語や個人カード・復習の滞留にも左右されます。個別追加は別操作です。設定はToday右上。読解の既知語形は別途自己申告します。")
                        .font(.subheadline)
                }
                Section("教材について") {
                    Text("標準語彙帳はAI編集草稿です。レベルは暫定、字幕の頻度は照合済みの語形の順位です。未照合の項目に順位を付けていません。母語話者校閲は未実施です。")
                        .font(.caption)
                }
            }
            .navigationTitle("単語学習の使い方")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
    }

    private func step(_ title: String, _ description: String, _ symbol: String) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(description).font(.subheadline)
            }
        } icon: {
            Image(systemName: symbol)
        }
    }
}

private extension VocabularyMode {
    var studyExplanation: String {
        switch self {
        case .recognition: "外国語を見て日本語の意味を思い出す"
        case .production: "日本語を見て外国語の綴りを自力で書く"
        case .listening: "音声だけを聞いて意味を思い出す"
        case .inflection: "原形と文法情報から指定された語形を書く"
        }
    }
}

private struct VocabularyPreviewBatch: Identifiable {
    let id = UUID()
    let words: [CoreWord]
    let language: Language
}

private struct VocabularyPreviewView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    let batch: VocabularyPreviewBatch
    @State private var index = 0
    @State private var result: String?

    var body: some View {
        NavigationStack {
            List {
                if let result {
                    Section("予習の完了") {
                        Text(result)
                        NavigationLink {
                            VocabularyReviewView(language: batch.language)
                        } label: {
                            Label("想起練習を始める", systemImage: "rectangle.stack")
                        }
                        Text("練習は既存の復習上限に従います。期限が来ている他のカードが先に出ることもあります。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } else if batch.words.indices.contains(index) {
                    let word = batch.words[index]
                    Section {
                        ProgressView(value: Double(index + 1), total: Double(batch.words.count))
                        Text("\(index + 1) / \(batch.words.count) 項目")
                            .font(.caption).foregroundStyle(.secondary)
                        HStack {
                            Text(word.lemma).font(.largeTitle.bold())
                            Spacer()
                            SpeechButton(text: word.lemma, language: word.language)
                        }
                        if let reading = word.reading { Text(reading).font(.body.monospaced()) }
                        Text(word.meaningJa).font(.title2)
                        Text(word.level.displayName).font(.caption)
                    }
                    if !word.usageJa.isEmpty {
                        Section("使い方") { Text(word.usageJa) }
                    }
                    if !word.example.isEmpty {
                        Section("例文") {
                            Text(word.example)
                            SpeechButton(text: word.example, language: word.language)
                            if let reading = word.exampleReading { Text(reading).font(.caption.monospaced()) }
                            Text(word.exampleTranslationJa).foregroundStyle(.secondary)
                        }
                    }
                    if !word.forms.isEmpty {
                        Section("主な語形") {
                            ForEach(word.forms) { form in
                                LabeledContent(form.features, value: form.display)
                            }
                        }
                    }
                    Section {
                        if index + 1 < batch.words.count {
                            Button("確認した・次の単語へ") { index += 1 }
                                .buttonStyle(.borderedProminent)
                        } else {
                            Button("確認完了・学習に登録") { finish() }
                                .buttonStyle(.borderedProminent)
                        }
                        Button("前の単語へ") { index -= 1 }.disabled(index == 0)
                        Text("最後に登録するまでカードは作成しません。確認しただけでは習得済みになりません。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } else {
                    Text("予習する語彙がありません。")
                }
            }
            .navigationTitle("新しい単語の予習")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(result == nil ? "中止" : "閉じる") { dismiss() }
                }
            }
        }
    }

    private func finish() {
        let candidates = store.vocabularyService.previewCandidates(batch.words, language: batch.language,
            cards: store.cards, logs: store.reviewLogs, options: store.studyOptions)
        let added = store.enrollVocabulary(candidates)
        let registered = batch.words.filter {
            !store.vocabularyService.cards(for: $0, in: store.cards).isEmpty
        }.count
        result = "\(batch.words.count)項目を確認しました。新規カード \(added)枚、登録済み \(registered)項目。上限や既存登録の変化で追加できなかった語は、次の候補に残ります。"
    }
}
