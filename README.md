# キモチイイ漢字変換 (kimochi-ii-kannji)

文脈を読んで変換する、自分で育てる macOS 用の日本語入力。開発の初期段階で、動作は保証できません。

目指すのは、ざーっと打っても直さずに通る、疲れない変換です。内部の識別子には旧名の `iikanjikey` を使っています。

## できること

- 左の文章を読んだニューラルかな漢字変換（Zenzai）
- 入力中の予測候補と入力ミス補正
- 大文字で始めると英語のまま入力（`Androidya` → Androidや）
- 「かお」「いぬ」などの読みで絵文字、`z.` → … などの記号
- 自分の辞書（`~/Library/Application Support/iikanjikey/dictionary.tsv`、「読み<TAB>単語」）
- 確定した変換の学習

JIS キーボードを前提にしています。

## ビルドとインストール

Apple Silicon の Mac と Swift 6.1 以上が必要です。

```bash
mkdir -p models
curl -L -o models/zenz-v3.2-small-Q5_K_M.gguf \
  https://huggingface.co/Miwa-Keita/zenz-v3.2-small-gguf/resolve/main/ggml-model-Q5_K_M.gguf
./app/build.sh install
```

ログアウトして再ログインし、「システム設定」→「キーボード」→「入力ソース」で「キモチイイ漢字変換」を追加します。

## 構成

- `app/Sources/IMECore` … キー操作と変換（macOS の入力の仕組みに依存しない）
- `app/Sources/iikanjikey` … InputMethodKit とのつなぎ、候補ウィンドウ
- `app/Sources/selftest` … 自動テスト（引数にモデルのパスを渡す）
- `engine-test` … 同音異義語の変換を比べる実験

## 利用しているもの

- [AzooKeyKanaKanjiConverter](https://github.com/azooKey/AzooKeyKanaKanjiConverter)（MIT License）
- [zenz-v3.2-small](https://huggingface.co/Miwa-Keita/zenz-v3.2-small-gguf)（CC BY-SA 4.0、このリポジトリには含みません）

## ライセンス

MIT License（[LICENSE](LICENSE)）
