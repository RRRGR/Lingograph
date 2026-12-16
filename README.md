# Lingograph

日本語話者向けのiPhone・iPad語学学習アプリ。体系的な教科書、手書き・記述問題、AI採点、単語学習、間隔反復、チャットからの語彙登録を一つにまとめます。

## はじめに

- [アプリの使い方](docs/USER_GUIDE.md)：Today、Lessons、Vocab、Review、Chatの役割。初めてならここから。
- [教育・教材設計の考え方](docs/PEDAGOGY.md)：CEFR、Four Strands、既習範囲、間隔反復。
- [教科書の制作手順](docs/TEXTBOOK_AUTHORING.md)／[単語帳の制作手順](docs/VOCABULARY_AUTHORING.md)：原稿、出典、編集、再生成、校閲。
- [品質基準と公開条件](docs/QUALITY_STANDARDS.md)／[AI制作・査読プロンプト](prompts/README.md)：教材を増やす開発者・AI向け。
- [AI開発者のルール](AGENTS.md)

## 現在の教材

広東語（香港口語・繁体字）、ドイツ語、韓国語、スウェーデン語、フィンランド語。A0〜B2は暫定的な教材の範囲で、認定コースでも完全なB2到達保証でもありません。

教科書v4は各言語36課、全180課、60読解、2,325問。標準単語帳v1は各言語50項目、全250項目。語義、レベル、翻訳、自然さには独立した母語話者校閲が必要です。単語帳の各項目はAI編集草稿。頻度順位は4言語の字幕語形の照合結果で、広東語の頻度は未収録です。

- [教科書v4](curriculum/V4.md)・[v3](docs/curriculum-v3.md)・[v2](docs/curriculum-v2.md)
- [単語帳v1の仕様](vocabulary/README.md)・[出典とライセンス](vocabulary/ATTRIBUTION.md)
- [教材の品質レポート](curriculum/quality-report.json)・[語彙の品質レポート](vocabulary/report.json)

## 開発と再生成

Node.js 20以降、Swiftテスト・iOSビルドは対応するmacOS/Xcode環境を使用します。

```sh
node curriculum/build.mjs --check
node --test curriculum/compiler.test.mjs
node vocabulary/build.mjs --check
node --test vocabulary/compiler.test.mjs
python3 -m unittest discover -s server
swift test
```

原稿の変更後は --check を付けずに該当ビルドを実行し、生成物とレポートもコミットしてください。生成された content/ のJSONを直接編集しないでください。iOSプロジェクトは Lingograph.xcodeproj。同期サーバーの説明は [server/README.md](server/README.md) を参照してください。GitHub Actionsが教材・サーバー・Swiftテストを実行します。
