# Lingograph 教材 v2（基幹カリキュラム）

## 対象と範囲

日本語母語話者向け。広東語（香港口語・繁体字）とドイツ語は A0〜B2、韓国語とスウェーデン語は A0〜A2。
各レベル3課の基幹カリキュラム（全48課）。A0は便宜的な入門区分。CEFRレベルは学習順序の目安であり、網羅的なCEFRコースでも認定教材でもない。特にB1/B2は短い記述練習の入口にすぎない。

## 設計原則

- Can-doから逆算して場面、言語項目、例文、記述課題を選ぶ。解説では日本語との違い・誤り・使い分けを示す。
- 各課の新規問題4問は、基本的な再現から複数文の応用へ進む。直前の課の第1問と3課前の第2問を累積復習として再利用する。これは課数基準の復習であり、時間基準のSRSとは別。復習カードの機能は既存のものを利用する。
- Four Strandsを参考に、例文の読解・TTS・音読・言語知識・記述・再想起を組み合わせる。実際の活動時間の均等化や発音・自由会話の自動評価は未実装。
- 広東語は全文Jyutpingを許容解に含める。単語の読みだけを全文の正答にしない。言語固有の語順・活用・声調を明示する。
- 語彙の導入と例文を構造化し、原稿から決定的にJSONを生成する。既習語彙率や文法難易度を機械的に保証するものではない。今後、言語別の語彙表・文法依存表・コーパス検査を追加する。

## 編集と検証

Node.js 20以降。各言語の原稿は `curriculum/v2/<language>.txt`。各行は縦棒区切り。

- @level | 課名 | Can-do | 文法項目（中点区切り） | 解説 | 誤りと注意
- E | 語彙 | 意味 | 読み（広東語のみ） | 例文 | 訳 | 例文の読み（広東語のみ）
- P | 日本語問題 | 正答 | 許容解 ... （広東語では全漢字解答に対応する全文Jyutpingを末尾に並べる）

```sh
node curriculum/build.mjs
node curriculum/build.mjs --check
# macOS + Swift/Xcode
swift test
```

生成時にレベル順序、必須行、ID、重複、正答、広東語の声調番号形式と漢字数・音節数の整合を検査する。--check は生成済みJSONとの差分と旧JSON混在も検出する。音節数は発音の正しさを保証しない。生成物を直接編集せず、原稿を修正して再生成すること。

## 既存データへの影響

旧教材本文を再利用せず、全教材のIDをv2で新規発行。以前の回答履歴・カードは削除しないが、新しい教材の進捗には紐づかない。UIの「回答済み」は採点結果を問わず回答した問題の数で、習得を意味しない。

## 参考にした公開アプローチ

- CEFR: https://www.coe.int/en/web/common-european-framework-reference-languages
- Paul Nation, The Four Strands: https://doi.org/10.2167/illt039.0
- Language Course Compiler: https://github.com/erikvullings/language-course-compiler （構造化・機械検証の発想）
- FreeLingo: https://github.com/artcc/freelingo （言語・レベル別カリキュラム）
- Duolingo: https://blog.duolingo.com/large-language-model-duolingo-lessons/ （構造化された生成と人間による選別）

他プロジェクトの教材・コードの転載は行っていない。言語別の専門家・母語話者による校閲は未実施。公開前に自然さ、翻訳、発音、許容解、対象レベルをレビューすること。
