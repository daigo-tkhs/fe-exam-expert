# FE試験エキスパート 学習システム

基本情報技術者試験（FE）合格に向けた**スキル駆動型**学習リポジトリ。
AI学習バディと構造化データで、暗記に頼らない本質理解を目指す。

---

## 目標

| 項目 | 内容 |
|------|------|
| 試験 | 基本情報技術者試験（FE） |
| 対象シラバス | Ver.8.2（令和8年度最新） |
| 目標受験月 | 2026年4月 |
| 目標スコア | 科目A・B ともに700点以上 |

---

## ディレクトリ構成

```
fe-exam-expert/
├── SKILL.md          # スキル定義・FE試験概要・開発指針
├── README.md         # このファイル
├── Roadmap.md        # マイルストーン・週次計画
├── .gitignore
│
├── agents/           # AI学習バディ・プロンプト定義
│   ├── buddy.md      # 学習バディの基本プロンプト
│   ├── explainer.md  # 解説エージェント（5行説明テンプレート）
│   └── driller.md    # 弱点ドリル生成エージェント
│
├── assets/           # 問題データ・静的リソース
│   ├── questions/    # 科目A・B 問題JSON
│   ├── diagrams/     # 図解・フローチャート画像
│   └── scores/       # 演習スコアCSV（時系列蓄積）
│
├── eval-viewer/      # 進捗可視化ダッシュボード
│   ├── index.html    # スコアビューワー
│   ├── chart.js      # グラフ描画
│   └── data/         # 可視化用データ
│
├── references/       # シラバス差分・学習メモ
│   ├── syllabus-diff.md   # Ver.8.1→8.2 変更点
│   ├── weak-points.md     # 個人の弱点メモ
│   └── glossary.md        # 用語集
│
└── scripts/          # 自動化スクリプト
    ├── format_questions.rb  # 問題データ整形
    ├── calc_score.rb        # スコア集計
    └── export_summary.sh    # 週次サマリー出力
```

---

## クイックスタート

### 1. リポジトリのセットアップ

```bash
git clone <your-repo-url>
cd fe-exam-expert
```

### 2. 学習バディを起動する

`agents/buddy.md` のプロンプトをClaude / ChatGPTに貼り付けて学習セッション開始。

### 3. 演習問題を解く

`assets/questions/` 以下のJSONを参照し、`scripts/calc_score.rb` でスコアを記録。

### 4. 進捗を確認する

`eval-viewer/index.html` をブラウザで開いてスコア推移を可視化。

---

## 学習フロー

```
シラバス項目を読む
      ↓
AI バディに「5行で説明して」と依頼
      ↓
自分の言葉で説明してみる
      ↓
演習問題を解く → スコア記録
      ↓
弱点項目をドリル強化
      ↓
週次レビュー（Roadmap.md を更新）
```

---

## 関連リソース

- [IPA公式 シラバスVer.8.2](https://www.ipa.go.jp/shiken/syllabus/fe.html)
- [過去問・サンプル問題](https://www.ipa.go.jp/shiken/mondai-kaiotu/fe.html)
- [基本情報技術者試験ドットコム](https://www.fe-siken.com/)

---

## ライセンス

個人学習用。問題データの著作権はIPAに帰属します。
