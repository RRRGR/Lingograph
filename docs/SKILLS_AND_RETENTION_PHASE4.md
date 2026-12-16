# V5 第4段階：Can-do・発音・時間を空けた復習

2026-12-16、PR #9マージ後のmainを基準。

## 実装範囲

- 全180課の既存Can-doと2,325問題を対応付け、記述・語形/文法・書き取り・読解・ガイド付き作文の練習数を生成。
- 全5言語×5レベルに25の自己確認用応用課題（課題、確認観点、隠した回答例）。既習表現の再使用を中心とする。既存問題と一部内容が重なるため、未見能力試験とは扱わない。自由な別解を認め、採点履歴に追加しない。
- 入門課に各3、計15の発音活動（広東語の声調・有気音・入声、独語の母音長・ウムラウト・ch、韓国語の子音対立・パッチム/連音・鼻音化、瑞語の音長・母音・強勢、芬語の母音長・子音長・母音調和/強勢）。文字の対比、音声の聴取、発音の模倣を組み合わせる。音声は既存の端末TTSのみ。正しい言語の音声を取得できない場合は表示して再生しない。母語話者録音、音響評価、聴き分けの独立採点は未実施。
- 既存Attemptから回答済み、最新正答、7日以上の連続正答の期間を経た再正答、再試行候補を計算。最新誤答で正答期間をリセット。未来・削除・別課・未知IDを除外する。過去の完了フラグを定着と読み替えない。旧データの回答済みIDは保持するが、その事実だけでは正答履歴を捏造しない。7日は暫定の制作上の目安。
- 会話・発話・意味を理解する聴解は未評価と明示。既存レッスン完了判定、データ保存形式、問題ID、SRS、語彙ID、同期は変更しない。

## 参考資料

CEFRの技能別・音韻能力の考え方（公式評価の再現ではない）:
https://www.coe.int/en/web/common-european-framework-reference-languages/cefr-descriptors
https://www.coe.int/en/web/common-european-framework-reference-languages/phonology-in-the-classroom

発音活動の一部の根拠:
- 広東語声調・Jyutping: https://jyutping.org/en/learn/
- ドイツ語音長・chの説明: https://goetheacademy.com/blog/german-pronunciation-tips/ （Goethe-Institut公式と同一視しない）
- 韓国語標準発音規則: https://korean.go.kr/kornorms/m/m_regltn.do?regltn_code=0004
- スウェーデン語の音長: https://swedishmeter.com/swedish-pronunciation.html
- フィンランド語の音長: https://jkorpela.fi/finnish/Phonetic_structure.html

資料は規則や対比の確認用。説明・課題は独自編集草稿で、全発音・全語義・自然さの独立校閲ではない。

## 検証・残課題

5言語の生成関数を各2回実行し再現性と既存課・問題IDを照合。NodeとSwiftの回帰テストを追加した。Node CLI全スイート・Swift/Xcode・実機TTSはCI/実機で別途確認する。

残課題: 未見の問題バンクと評価記録、学習者による保持率検証、実際の聴解/会話/発話の評価、音声の母語話者確認。今回のCan-doは既存目標に基づく練習計画であり、公式CEFR評価の完了ではない。次は言語ごとの頻度・実用性・機能語・語法に基づく初級語彙の拡張を小さなバッチで実施する。
