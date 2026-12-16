# V5 教材信頼性改善と次の実装計画

監査・実装日: 2026-12-16。対象: Curriculum V4 / Core Vocabulary V1。日本語母語話者を対象とする。既存レベル、課・問題・語彙IDを保持する。

## このPRで実施

- V4の語彙107出現（106個の異なるlexeme ID）にX行を用意し、例文と対訳を明示的に対応付けた。E行は変更せず、ディクテーション・穴埋め・課の問題IDは保持した。原形・既存の語形を含まない例文を拒否する。意味・自然さの独立査読は未実施。
- 全5言語の教材を再生成。180課・60読解・2,325問・450ディクテーション・399語形/穴埋め・10作文は維持。
- Jyutpingの形式検査を共通化し、声母・韻母の組合せ候補および入声の声調番号を検査。辞書による漢字・語義に対応する読みの検証とは区別する。
- 自由作文のOCR/完全一致採点をサービスで拒否し、画面ではAI採点のみ。AIキーがない場合は模範解答による未採点練習を許可。既存の完了判定、過去の履歴、その他の問題の採点は変更しない。
- 標準語彙26項目の語形・語法説明を修正。特にスウェーデン語のsupinum、フィンランド語のparempiとparemminの区別。全250項目の既存IDと頻度一致188件を保持。すべてai_draftのまま。既存のカードを削除・上書きしない。語形カードのIDは語形文字列に基づくため、新規のparemmanカードと既存paremminカードは別物として扱う。
- 品質レポートに明示例文数、計画上の語形カバー率という測定単位、暫定レベル別語彙数・独立査読数を追加。

## 参照と確認範囲

- 香港語言学学会 Jyutping scheme: https://lshk.org/jyutping-scheme/ ; https://jyutping.org/en/jyutping/ （音節形式、声調。語ごとの読みの辞書照合ではない）
- スウェーデン語 Institutet för språk och folkminnen: https://frageladan.isof.se/faqs/27831 ; https://www.isof.se/dialekter/pa-gang/dialektbloggen/inlagg/2022-04-01-passiv-pa-flera-satt---gutnisk-passivering-i-ett-nordgermanskt-perspektiv （supinumとparticipの区別）
- フィンランド語 Kielitoimiston ohjepankki: https://kielitoimistonohjepankki.fi/ohje/vertailuilmauksia-parhaiten-vai-parhaimmin-tavan-adverbit/ ; https://www.kielitoimistonsanakirja.fi/parempi （parempiとparemminの区別）
- 韓国語 国立国語院: https://krdict.korean.go.kr/kor/dicSearch/SearchView?ParaWordNo=19896 （고려하다の語法）
- 上記は参照した範囲のみ。外部の定義や例文は転載せず、独立母語話者レビュー済みとはしない。未修正の語彙や旧教材の全件校閲は未実施。

## 次のPRの優先順位と受け入れ基準

| ID | 優先度 | 実装 | 受け入れ基準 |
|---|---|---|---|
| LING-04 | P0 | 250語彙全件と旧例文の独立校閲 | 項目ID、指摘、根拠URL/版、修正、査読者の種別・日付を記録。未確認を明示 |
| LING-05 | P1 | Lexeme/Sense/Form/Example/Evidence の構造化 | 既存ID、同期、カード履歴を回帰試験。語形を別見出し語として水増ししない |
| LING-06 | P1 | 品質検査拡張 | 語義/翻訳/発音の未確認数、曖昧問題、依存関係をレポート。既知率・学習効果と区別 |
| LING-07 | P1 | 言語別Can-doと文法DAG | 各課の到達課題と前提を先に定義し、未知参照・循環・前方参照をCIで拒否 |
| LING-08 | P1 | 発音の基礎 | 広東語声調/韓国語連音/独語音長/瑞語母音・強勢/芬語音長と調和。TTSと人間の音声・発音評価を区別 |
| LING-09 | P1 | A1累積600項目/言語を目標に拡張 | 言語固有の頻度・学習場面・語法を根拠に100〜250項目ずつ。全件独立査読、ライセンス確認 |
| LING-10 | P1 | 習得判定 | 学習済・練習合格・未見問題・遅延テストを分離。過去履歴は保持 |
| LING-11 | P1 | 会話・ロールプレイ | 意味のある入力/出力、言語形式、流暢さの練習を計画。課題達成と文法を別評価 |
| LING-12 | P2 | 読解の実際の既知率 | 導入済み語形、自己申告、認識、産出、定着を混同しない |
| LING-13 | P2 | A2累積1500項目/言語 | 語義・語形を検証。独立した生活場面の評価課題を付ける |
| LING-14 | P2 | B1/B2長文・作文 | 複数ジャンル、論旨・情報源・含意を問う未見教材を追加 |
| LING-15 | P3 | FSRS検討 | 既存レビュー履歴の移行と再現性、復習負荷・保持率を比較 |
| LING-16 | P3 | B2累積5000項目/言語 | 量だけでなく辞書・語義・コーパス・独立査読の根拠を記録 |

600/1500/5000は制作目標でありCEFR公式語彙要件ではない。全言語で同じ訳語セットを機械的に選ぶことは避ける。ネイティブ校閲、音声収録、実機評価、学習者による到達度検証は外部依存として扱う。

## 再現コマンド

```sh
node curriculum/build.mjs --check
node --test curriculum/compiler.test.mjs
node vocabulary/build.mjs --check
node --test vocabulary/compiler.test.mjs
swift test
```

この変更の作業環境ではGitHubへの直接cloneが不可。GitHub接続で取得したコンパイラ関数をJS実行環境で実行し、5言語の生成を各2回照合し、語彙生成の再現性・ID一致を確認した。Node CLIの全テスト、Swift/Xcodeおよび実機確認はGitHub Actions/Apple環境で別途確認する。
