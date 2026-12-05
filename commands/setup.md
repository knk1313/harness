---
description: リポジトリに足りない開発の土台ファイル（Issue/PRテンプレート、AGENTS.mdなど）を足す
argument-hint: [リポジトリのパス]
---

# setup

開発の土台になるファイルのうち、足りないものだけをリポジトリに足す。

## 1. 足りないものを調べる

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/setup/check.sh <リポジトリのパス>
```

`missing` の項目を足すかどうかを表に照らして決め、一覧にして利用者に見せる。「全部」「いつもの構成」と言われたら、表の全部を足す。

| ファイル | 足す時期 |
| --- | --- |
| `.gitignore` | いつでも。最初に足す |
| `.env.example` | コードが環境変数を読むとき |
| `AGENTS.md`、`CLAUDE.md` | いつでも |
| `.github/ISSUE_TEMPLATE/`、`.github/pull_request_template.md` | いつでも |

既存のファイルは、書き換えず、消さない。利用者が書き足した内容が入っているためである。扱いは次の3通りに分ける。

- 聞かずに追記する：`.gitignore` の足りない行と、`AGENTS.md` の足りない節。末尾に足し、報告に書く
- 聞かずに残す：テンプレートと同じ役割を果たしているとき（例：CLAUDE.mdの中身が `@AGENTS.md` だけ）
- 聞いてから直す：既存の内容を直す、移す、消す必要があるとき

`AGENTS.md` がツール（`create-next-app` など）の決まりだけのときは、それを先頭に残し、ない節を下に足す。

## 2. テンプレートを埋めて置く

テンプレートは `${CLAUDE_PLUGIN_ROOT}/templates/setup/` にある。`{{...}}` はリポジトリを読んで埋め、埋められないものは利用者に聞く。

| 置く先 | テンプレート | 合わせること |
| --- | --- | --- |
| `.gitignore` | `gitignore-base` | 言語の分を足す（Node：`node_modules/`、`dist/`。Python：`.venv/`、`__pycache__/`）。既存の `.env*` の行が `.env.example` を除外するなら、`!.env.example` を足す |
| `.env.example` | なし | 環境変数の名前を並べ、値は空にする。名前ごとに用途を一行で書く |
| `AGENTS.md` | `AGENTS.md` | `{{COMMANDS}}` を、インストール・テスト・lint・ビルド・起動のコマンドの表にする。`package.json`、`Makefile`、READMEから拾い、ないものは行ごと消す。ビルドが型の検査を兼ねるときは「ビルド（型の検査を含む）」と書く。「仕様はテストに書く」の節は、テストがないリポジトリでも残す |
| `CLAUDE.md` | `CLAUDE.md` | そのまま。CLAUDE.mdだけがあるときは、中身をAGENTS.mdへ移すかを利用者に聞く |
| `.github/ISSUE_TEMPLATE/` | `ISSUE_TEMPLATE/` | そのまま |
| `.github/pull_request_template.md` | `pull_request_template.md` | そのまま |

AGENTS.mdの規約（gitを操作しない、コミットのprefixなど）は、利用者のいつもの決まりである。リポジトリに別の決まりがあれば、そちらに合わせて書き換える。

## 3. 確かめて報告する

- `check.sh` をもう一度実行し、残った `missing` を理由つきで報告する
- 足したファイルと、`TODO` を残した箇所を報告する
- コミットは利用者が頼んだときだけ行い、種類ごとに分ける（例：`chore: Issue と PR のテンプレートを追加する`）
