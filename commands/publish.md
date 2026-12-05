---
description: リポジトリを公開する前の点検・秘密情報の検査・ファイル整備・README校正・GitHub設定を進める
argument-hint: [リポジトリのパス]
---

# publish

GitHubのリポジトリを公開できる状態にする。次の5つを、この順に進める。

1. 点検（読み取りだけ）
2. 秘密情報・個人情報の検査（読み取りだけ）
3. ファイルの追加と削除
4. READMEの仕上げと校正
5. GitHubの設定（外から見える変更）

1と2の結果は先に利用者へ見せ、そのあと3以降に進む。何を直すかを利用者が選べ、手戻りも減る。

## 1. 点検

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/publish/audit.sh <リポジトリのパス>
```

ファイルとGitHubの設定（`gh` でログイン済みなら）を調べ、`OK`／`NG`／`--` のチェックリストを出す。`--` は用途によって要否が変わる項目で、READMEから用途を読み取って判断し、利用者に示す。

結果は貼らず、`NG` と判断が要る `--` だけを、3〜5のどこで直すかに振り分けて短くまとめる。

## 2. 秘密情報・個人情報の検査

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/publish/scan.sh <リポジトリのパス>
```

現在のファイルとコミット履歴から、鍵・トークン、メールアドレス、電話番号、ローカルの絶対パス、消したが履歴に残るファイル、コミットの作者のアドレスを探す。gitleaksが入っていれば、それも使う。

出るのは誤検出を含む候補である。1件ずつ前後を見て分ける。

- テスト用のダミー：問題なし
- 見本のデータ：架空の値にそろえる（`example.com`、`000-0000-0000` など）。入力形式の例（「例：03-1234-5678」）は、変えるかを利用者に聞く
- 本物の秘密情報：まず利用者に伝え、**その鍵を無効にして作り直してもらう**。ファイルから消しても、履歴と複製先には残るためである。履歴から消すか（`git filter-repo` など）は利用者が決める。force pushを伴い、取り消せない
- コミットの作者のアドレス：個人のアドレスが出ていることを伝えるだけにする

## 3. ファイルの追加と削除

消すものは、次のとおり。消す前に一覧を利用者に見せる。

- 作業用の文書（PROGRESS.md、調査メモなど）。残す価値のある判断は `docs/decisions.md` などに移してから消す。コードのコメントから参照されている文書は消さない
- 使っていないコード、やめた機能、テスト用の一時ファイル
- 消したファイルに対する `.gitignore` の指定

足りないファイルは、`${CLAUDE_PLUGIN_ROOT}/commands/setup.md` の「2. テンプレートを埋めて置く」に従って足す。

publicにするときは、OSSかどうかにかかわらず `.github/dependabot.yml` を足す。
テンプレートは `${CLAUDE_PLUGIN_ROOT}/templates/publish/dependabot.yml` で、使うエコシステムのブロックだけを残し、`directory` を合わせる。

OSSとして出す（他の人に使ってもらい、IssueやPRを受け付ける）かを利用者に聞く。OSSにするときだけ、次の3つを `${CLAUDE_PLUGIN_ROOT}/templates/publish/` から足す。OSSにしないときは、READMEのライセンスの節、`package.json` の `license`、非公開の脆弱性報告も扱わない。

| 置く先 | テンプレート | 合わせること |
| --- | --- | --- |
| `LICENSE` | `LICENSE-MIT` | 年と著作権者（`git config user.name` か、他のリポジトリのLICENSE）。MIT以外にするかは先に聞く |
| `SECURITY.md` | `SECURITY.md` | 想定している使い方（ローカルだけか、ネットワークに出すか）、対象と対象外、owner/repo |
| `CONTRIBUTING.md` | `CONTRIBUTING.md` | `{{CHECK_COMMANDS}}` を検査のコマンドにする。画面があればスクリーンショットの決まりを足す。AGENTS.mdがあれば、冒頭に「人間向けの一般規約は[CONTRIBUTING.md](CONTRIBUTING.md)を参照。」を足す |

`package.json` があれば、`name` をリポジトリ名にそろえ、`description` と `repository` を足す。OSSにするなら `license` も足す。

## 4. READMEの仕上げと校正

READMEに次の節があるかを見て、足りないものを書く。

- 冒頭：何をするものか（一文）、誰向けか
- 使い方（インストールから最初の実行まで）、動作環境
- 画面があれば、最新の画面の写真
- OSSにするなら、ライセンス
- 海外の利用者を見込むなら、README.en.md

書き終えたら、今回書いたり直したりした日本語の文書を、docs-rulesで校正する。

## 5. GitHubの設定

`${CLAUDE_PLUGIN_ROOT}/references/publish/github-settings.md` のコマンドで設定する。外から見える変更なので、変える項目と値の一覧を利用者に見せ、承認を得てから実行する。

- About：説明、topics、ホームページのURL
- Wikiの無効化、マージしたブランチの自動削除
- mainの保護（Ruleset）。入れるとmainに直接pushできなくなるため、そのことを伝え、最後に入れる
- secret scanningとpush protection、Dependabot alertsとsecurity updates
- OSSにするなら、非公開の脆弱性報告
- 用途に応じて：テンプレートリポジトリ、Discussions、GitHub Pages、Release

リポジトリをpublicにする操作は、利用者がはっきり頼んだときだけ、すべての作業の最後に行う。公開していた間に複製された内容は、非公開に戻しても消えない。

## 報告

- 3と4の変更は、種類ごとにコミットを分ける。pushは利用者が頼んだときだけ行う
- 最後に `audit.sh` をもう一度実行し、残った `NG` と、意図して残した項目を理由つきで報告する
