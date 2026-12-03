# Lingograph 教材JSON仕様

このドキュメントは、`content/` 以下に置く教材JSONの構造を説明します。
教材は人間が編集しやすいJSONを原本とし、将来的には検証ツールや変換ツールでアプリ用JSON、SQLite、またはcontent bundleへ変換できる前提です。

## 配置

教材ファイルは言語とレベルごとに分けて配置します。

```text
content/
  cantonese/
    a0/
    a1/
    a2/
  german/
    a0/
    a1/
    a2/
  korean/
    a0/
    a1/
    a2/
  swedish/
    a0/
    a1/
    a2/
```

各レベルディレクトリには複数の `.json` ファイルを置けます。
アプリは該当ディレクトリ内のすべてのJSONをファイル名順に読み込みます。

例:

```text
content/german/a1/unit_01.json
content/german/a1/unit_02_grammar.json
```

## 命名

JSONのキーは `snake_case` を使います。
Swift側のモデルでは `camelCase` に変換して読み込みます。

使える言語ID:

| 言語 | `language` |
| --- | --- |
| 広東語 | `cantonese` |
| ドイツ語 | `german` |
| 韓国語 | `korean` |
| スウェーデン語 | `swedish` |

使えるレベルID:

| レベル | `level` |
| --- | --- |
| A0 | `a0` |
| A1 | `a1` |
| A2 | `a2` |
| B1以降の拡張用 | `b1`, `b2`, `c1`, `c2` |

ローダーは `a0` から `c2` までのディレクトリを見に行きます。
現在の教材はA0/A1/A2が中心ですが、`b1` や `b2` のJSONを追加すれば同じ形式で読み込めます。

## トップレベル

各JSONファイルは `ContentManifest` です。

```json
{
  "language": "german",
  "level": "a1",
  "units": []
}
```

| フィールド | 型 | 必須 | 説明 |
| --- | --- | --- | --- |
| `language` | string | yes | ファイル内の教材言語。配置ディレクトリと一致させます。 |
| `level` | string | yes | ファイル内の教材レベル。配置ディレクトリと一致させます。 |
| `units` | array | yes | Unit配列。1ファイルに複数Unitを入れられます。 |

## Unit

```json
{
  "id": "german-a1-unit-2",
  "language": "german",
  "level": "a1",
  "title_ja": "文法の基礎",
  "lessons": []
}
```

| フィールド | 型 | 必須 | 説明 |
| --- | --- | --- | --- |
| `id` | string | yes | Unitの一意ID。推奨形式は `{language}-{level}-unit-{number}`。 |
| `language` | string | yes | トップレベルの `language` と一致必須。 |
| `level` | string | yes | トップレベルの `level` と一致必須。 |
| `title_ja` | string | yes | Unit名。日本語UIに表示されます。 |
| `lessons` | array | yes | Lesson配列。 |

## Lesson

```json
{
  "id": "german-a1-lesson-grammar-1",
  "language": "german",
  "level": "a1",
  "unit_id": "german-a1-unit-2",
  "title_ja": "定動詞の位置",
  "goal_ja": "基本文で動詞を2番目に置ける",
  "lesson_sections": [],
  "target_grammar": ["定動詞第2位"],
  "target_vocab": [],
  "exercises": []
}
```

| フィールド | 型 | 必須 | 説明 |
| --- | --- | --- | --- |
| `id` | string | yes | Lessonの一意ID。 |
| `language` | string | yes | トップレベルの `language` と一致必須。 |
| `level` | string | yes | トップレベルの `level` と一致必須。 |
| `unit_id` | string | yes | 親Unitの `id` と一致必須。 |
| `title_ja` | string | yes | Lesson名。 |
| `goal_ja` | string | yes | 学習目標。 |
| `lesson_sections` | array | yes | 解説本文。教科書的な説明、例文、注意点を入れます。 |
| `target_grammar` | array<string> | yes | このLessonの文法項目。 |
| `target_vocab` | array | yes | このLessonで扱う語彙。 |
| `exercises` | array | yes | Exercise配列。空は禁止です。 |

### Lesson Section

```json
{
  "id": "form",
  "title_ja": "形の作り方",
  "body_ja": "ドイツ語の平叙文では、定動詞を文の2番目の要素に置きます。",
  "examples": [
    {
      "id": "ex1",
      "text": "Ich lerne Deutsch.",
      "translation_ja": "私はドイツ語を学びます。"
    }
  ]
}
```

| フィールド | 型 | 必須 | 説明 |
| --- | --- | --- | --- |
| `id` | string | yes | Section内ID。Lesson内で一意にします。 |
| `title_ja` | string | yes | セクション見出し。 |
| `body_ja` | string | yes | 日本語の解説本文。改行 `\n` を使えます。 |
| `examples` | array | yes | 例文配列。空でも可。 |

教科書風のLessonでは、次のようなセクション構成を推奨します。

- `overview`: 文法の考え方
- `form`: 形の作り方
- `usage`: 使い方
- `mistakes`: 間違えやすい点
- `practice_note`: 練習の観点

### Example Sentence

```json
{
  "id": "ex1",
  "text": "Ich lerne Deutsch.",
  "translation_ja": "私はドイツ語を学びます。",
  "reading": null
}
```

| フィールド | 型 | 必須 | 説明 |
| --- | --- | --- | --- |
| `id` | string | yes | 例文ID。Section内で一意にします。 |
| `text` | string | yes | 学習言語の例文。 |
| `translation_ja` | string | yes | 日本語訳。 |
| `reading` | string/null | no | 例文全体の読み。広東語ではJyutpingを推奨します。 |

## Vocabulary Item

```json
{
  "id": "de-lernen",
  "language": "german",
  "term": "lernen",
  "reading": null,
  "meaning_ja": "学ぶ",
  "example": "Ich lerne Deutsch.",
  "example_translation_ja": "私はドイツ語を学びます。",
  "level": "a1",
  "example_reading": null
}
```

| フィールド | 型 | 必須 | 説明 |
| --- | --- | --- | --- |
| `id` | string | yes | 語彙ID。 |
| `language` | string | yes | 語彙の言語。Lessonと一致させます。 |
| `term` | string | yes | 単語・表現。 |
| `reading` | string/null | yes | 読み。不要な言語では `null`。広東語ではJyutpingを推奨します。 |
| `meaning_ja` | string | yes | 日本語の意味。 |
| `example` | string | yes | 学習言語の例文。 |
| `example_translation_ja` | string | yes | 例文の日本語訳。 |
| `level` | string | yes | 語彙レベル。Lessonと一致させます。 |
| `example_reading` | string/null | no | 例文全体の読み。広東語ではJyutpingを推奨します。 |

広東語の `reading` には普通話のpinyinではなく、Jyutpingを入れます。

```json
{
  "term": "你好",
  "reading": "nei5 hou2",
  "example_reading": "nei5 hou2"
}
```

韓国語の `reading` は必要に応じてローマ字転写や発音メモを入れられますが、MVPでは `null` でも構いません。

## Exercise

MVPのExerciseは「書いて答える問題」のみです。
UI側で手書き入力とキーボード入力を切り替えるため、JSON上の `type` は常に `handwriting_answer` を使います。

```json
{
  "id": "german-a1-ex-grammar-1",
  "type": "handwriting_answer",
  "language": "german",
  "level": "a1",
  "prompt_ja": "「私はドイツ語を学びます。」をドイツ語で書いてください。",
  "expected_answers": ["Ich lerne Deutsch."],
  "acceptable_answers": ["Ich lerne Deutsch"],
  "grading": {
    "checks": ["意味", "語順", "定動詞第2位"],
    "allow_minor_typos": true
  },
  "target_vocab": ["lernen", "Deutsch"],
  "target_grammar": ["定動詞第2位"]
}
```

| フィールド | 型 | 必須 | 説明 |
| --- | --- | --- | --- |
| `id` | string | yes | Exerciseの一意ID。 |
| `type` | string | yes | MVPでは `handwriting_answer`。 |
| `language` | string | yes | トップレベルの `language` と一致必須。 |
| `level` | string | yes | トップレベルの `level` と一致必須。 |
| `prompt_ja` | string | yes | 日本語の問題文。 |
| `expected_answers` | array<string> | yes | 正答例。空は禁止です。 |
| `acceptable_answers` | array<string> | yes | 許容解。空でも可。 |
| `grading` | object | yes | AI採点に渡す採点観点。 |
| `target_vocab` | array<string> | yes | 対象語彙。 |
| `target_grammar` | array<string> | yes | 対象文法。 |

`hints` フィールドは使いません。
問題画面はヒントに依存しない設計です。

### Grading Spec

```json
{
  "checks": ["意味", "語順", "活用"],
  "allow_minor_typos": true
}
```

| フィールド | 型 | 必須 | 説明 |
| --- | --- | --- | --- |
| `checks` | array<string> | yes | 採点時に重視する観点。 |
| `allow_minor_typos` | boolean | yes | 軽微な表記ゆれを許容するか。 |

## 完全な最小例

```json
{
  "language": "german",
  "level": "a0",
  "units": [
    {
      "id": "german-a0-unit-1",
      "language": "german",
      "level": "a0",
      "title_ja": "最初のあいさつ",
      "lessons": [
        {
          "id": "german-a0-lesson-1",
          "language": "german",
          "level": "a0",
          "unit_id": "german-a0-unit-1",
          "title_ja": "こんにちは",
          "goal_ja": "基本のあいさつを1文で書ける",
          "lesson_sections": [
            {
              "id": "intro",
              "title_ja": "Halloを使う",
              "body_ja": "Halloは日常的なあいさつです。親しい相手にも、初対面の相手にも使えます。",
              "examples": [
                {
                  "id": "ex1",
                  "text": "Hallo, Anna.",
                  "translation_ja": "こんにちは、アンナ。"
                }
              ]
            }
          ],
          "target_grammar": ["短いあいさつ文"],
          "target_vocab": [
            {
              "id": "de-hallo",
              "language": "german",
              "term": "Hallo",
              "reading": null,
              "meaning_ja": "こんにちは",
              "example": "Hallo, Anna.",
              "example_translation_ja": "こんにちは、アンナ。",
              "level": "a0"
            }
          ],
          "exercises": [
            {
              "id": "german-a0-ex-1",
              "type": "handwriting_answer",
              "language": "german",
              "level": "a0",
              "prompt_ja": "「こんにちは、アンナ。」をドイツ語で書いてください。",
              "expected_answers": ["Hallo, Anna."],
              "acceptable_answers": ["Hallo Anna."],
              "grading": {
                "checks": ["語句", "句読点"],
                "allow_minor_typos": true
              },
              "target_vocab": ["Hallo"],
              "target_grammar": ["短いあいさつ文"]
            }
          ]
        }
      ]
    }
  ]
}
```

## 整合性ルール

ローダーとテストで現在確認している主なルールです。

- `unit.language` はトップレベルの `language` と一致すること。
- `unit.level` はトップレベルの `level` と一致すること。
- `lesson.unit_id` は親Unitの `id` と一致すること。
- `lesson.language` はトップレベルの `language` と一致すること。
- `lesson.level` はトップレベルの `level` と一致すること。
- `lesson.exercises` は空にしないこと。
- `exercise.language` はトップレベルの `language` と一致すること。
- `exercise.level` はトップレベルの `level` と一致すること。
- `exercise.expected_answers` は空にしないこと。
- `exercise` に `hints` を追加しないこと。

IDはアプリ内で表示選択、学習進捗、Attempt、Card作成元の参照に使われます。
一度配布した教材のIDは、可能な限り変更しないでください。

## AIに教材生成を依頼するときの指示例

```text
Lingograph用の教材JSONを作ってください。

条件:
- language: german
- level: a1
- ファイル全体はContentManifest形式
- JSONキーはsnake_case
- Unitを1つ、Lessonを3つ作る
- 各Lessonには lesson_sections, target_grammar, target_vocab, exercises を必ず入れる
- Exercise typeは handwriting_answer のみ
- Exerciseに hints は入れない
- expected_answers は必ず1つ以上
- lesson.unit_id は親Unitのidと一致させる
- languageとlevelは全階層で一致させる
- 解説は日本語で、教科書のように詳しく書く
- 各Lessonのsectionは「文法の考え方」「形の作り方」「間違えやすい点」を含める
- JSON以外の文章は出力しない
```

広東語の場合は、追加で次の条件を入れます。

```text
- 広東語のreadingにはJyutpingを入れる
- 普通話のpinyinは使わない
- 声調番号を含める
```

## 将来の変換ツール向けメモ

現在のJSONは編集用の原本です。
将来的に変換ツールを作る場合は、次の処理を想定します。

- `content/` 以下のJSONをすべて読み込む
- 上記の整合性ルールを検証する
- ID重複を検出する
- `target_vocab` と `target_grammar` の参照関係を検証する
- JSONを正規化してアプリ用JSON、SQLite、またはバイナリcontent bundleに出力する
- 変換後の成果物だけをアプリに同梱し、元JSONは教材編集・レビュー用として管理する

## 教材 v3 の拡張

フィンランド語（`finnish`）を含む5言語でA0〜B2を扱います。各Lessonに任意の `learning_plan` を追加しました。前提課・導入語形・読解文・語形ごとの注釈・計画上の語彙率を定義します。詳細は [教材v3の仕様](curriculum-v3.md) を参照してください。
