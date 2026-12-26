# harness

[English](README.en.md)

Claude Codeで開発するための、コマンドの集まりです。

## 前提

- 実行環境は、Claude Codeだけです
- 依存は、bash、jq、標準のコマンドだけです

## 原則

- 安全は仕組みで守る。やってよいかを、モデルに判断させない
- 毎回起きてほしいことは、仕組みにする。文章で頼まない
- 手順はコマンドに、規範はAGENTS.mdに置く
- 毎回読ませるものは、最小にする
- 機械でできることは、機械で行う。ルールを文章で増やさない
- 開発に使うスキルはharnessに置く。汎用のスキルは、[skills](https://github.com/knk1313/skills)に置く

## 入れ方

```text
/plugin marketplace add knk1313/harness
/plugin install harness@harness
```

## コマンド

コマンドは `/harness:` を付けて呼びます。

| コマンド | 内容 |
| --- | --- |
| `/harness:check` | AGENTS.md の Commands の表にある検査を動かし、結果を同じ形で返す。権限の設定で確認や拒否になるコマンドと、人か分類器の審査が要るコマンドは飛ばす |
| `/harness:setup` | 足りない土台のファイル（AGENTS.md、CLAUDE.md、.gitignore、Issue・PRのテンプレート）と、権限のルールと sandbox の設定を足す |
| `/harness:publish` | 公開前の点検、秘密情報の検査、ファイルの整備、READMEの校正、GitHubの設定を進める |
| `/harness:review` | 差分を決まった観点でレビューして、セッションに返す（読み取りだけ） |

## スキル

依頼の内容に合うと、Claudeが自動で読みます。

| スキル | 内容 |
| --- | --- |
| [idea-sparring](skills/idea-sparring/SKILL.md) | 「こういうの作りたい」を、設計の前に壁打ちして構想メモ1枚にまとめる。「作らない」も結論に含める |
| [diff-review](skills/diff-review/SKILL.md) | 差分を決まった観点でレビューする。`docs/THREAT_MODEL.md` があれば、変更前の版を基準に使う。読み切れなかったファイルがあれば、未完了と返す。`/harness:review` もこれを読む |
| [verify-app](skills/verify-app/SKILL.md) | アプリを実際に動かして、変更した機能を証拠つきで確かめる。手順がなければ `docs/verify.md` に書く |
| [prototype](skills/prototype/SKILL.md) | 1つの疑問に答えるための、捨てる試作を作る。見た目、操作感、ロジック、技術の実現性、構成の5種類で、作り方と確かめ方を変える |
| [design-handoff](skills/design-handoff/SKILL.md) | 上位モデルで設計して計画ファイルに書き、実装を [implementer](agents/implementer.md) に渡す |
| [bug-fix](skills/bug-fix/SKILL.md) | 再現してから原因を証拠で絞り、最小の修正をして、同じ手順で確かめる。再現できないものを、直したことにしない |
| [product-doc](skills/product-doc/SKILL.md) | プロダクトの原則を、リポジトリの調査と数問の確認から `docs/PRODUCT.md` にまとめる。あれば、レビューと設計がこれを読む |
| [create-pr](skills/create-pr/SKILL.md) | リポジトリの手順とPRのテンプレートに沿って、PRを作る・更新する |
| [unattended-run](skills/unattended-run/SKILL.md) | 終わりの条件を先に決めて、席を外している間に最後まで進める。判断を1行ずつ残し、決めてほしいことをまとめて返す |
| [session-retro](skills/session-retro/SKILL.md) | 終わった作業の記録から、つまずいた所と、仕組みの直し方を出す。直すのは、選ばれたものだけ |

## 編集後の検査

コマンドを呼ばなくても、`Write` と `Edit` のあとに hook が自動で動き、変更したファイルだけを検査します。失敗はモデルに返ります。

- `.sh`：`bash -n`（shebang が bash と sh 以外なら飛ばす）
- `.json`：`jq empty`（tsconfig など、コメントを書く慣習のファイルは飛ばす）
- `.md`：リポジトリの AGENTS.md に1万字の上限があれば、超過を知らせる

シェルで書き換えたファイルは対象外です。止めるには、`/plugin` で harness を無効にするか、設定の `disableAllHooks` を使います（すべての hook が止まります）。

## 使用量の内訳

手元の会話の記録から、何がトークンを使ったかを出します（読み取りだけ）。コマンドではないので、このリポジトリを取得した場所で動かします。

```text
bash scripts/usage/report.sh [--days N] [記録のディレクトリ]
```

- 既定は、直近7日と `~/.claude/projects` です。bashとjqが要ります
- モデル別・プロジェクト別・日別のトークン、ツール別の呼び出し、Bashのプログラム別の結果の量、何度も読まれたファイル、hookなどで足された文脈を、本体（main）とサブエージェント（sub）に分けて出します
- `edits` は、そのモデルが呼んだ編集ツール（Edit、Writeなど）の回数です
- 会話の本文と、コマンドの引数は出しません。Bashはプログラムの名前（`npm test`など）だけを出し、つないだコマンドは先頭のものに数えます。鍵の形をした語は伏せますが、単語のようなパスワードをコマンドとして打ったものは、見分けられずに出ます。ファイルとディレクトリのパスは出るので、共有する前に確かめてください
- 記録の形式は公式に保証されたものではないので、Claude Codeの更新で数字が欠けることがあります

## レビューの効き目を測る

`diff-review` と、スキルなしの「レビューして」を、同じ差分で比べます。わざとバグを入れた差分と、直す所のない差分が、`evals/diff-review/` にあります。スキルやモデルを変えた後に、見つける力が落ちていないかを数で確かめられます。

今のケースは小さく、スキルなしでもほぼ全部見つかります。差を見るには、実際のレビューで見逃したものをケースに足してください（`before/` に変更前、`after/` に変更後、`expect.json` に場所。直せる場所が2つあれば `also` にも書く）。

```text
bash scripts/evals/review.sh run [--runs N] [--model 名前] [--case 名前] <結果のフォルダ>
```

- `claude -p` を、ケースの数 × 2 × N回呼ぶので、使用量を使います。1回の費用は `--budget`（既定は2ドル）で頭打ちにします
- 同じ結果のフォルダで動かし直すと、足りない分と失敗した分だけを実行します。モデル、費用の上限、スキル、ケースを変えたら、別のフォルダを使います
- 「直す必要あり」とした指摘だけを数えます。場所が合えば見つけたと数え、説明の中身までは見ません

## 構成

| 場所 | 中身 |
| --- | --- |
| `commands/` | コマンドの手順 |
| `skills/` | スキルの本体 |
| `agents/` | スキルが呼ぶサブエージェント。`implementer` は、計画の作業単位1つをSonnetで実装する |
| `hooks/` | 自動で動く hook の設定 |
| `scripts/` | コマンド、スキル、hook が呼ぶスクリプトと、手で動かす集計 |
| `templates/` | コマンドが埋めて置くファイル |
| `evals/` | レビューの効き目を測るための差分と、正解 |
| `tests/` | スクリプトとひな型の契約のテスト |
| `references/` | コマンドが必要なときだけ読む資料 |
