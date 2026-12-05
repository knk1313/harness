# GitHubの設定を変えるコマンド

`O/R` は `owner/repo` である。どれも外から見える変更なので、一覧を利用者に見せ、承認を得てから実行する。

## Aboutとリポジトリの機能

```bash
gh repo edit O/R \
  --description "一文の説明" \
  --homepage "https://github.com/O/R#readme" \
  --add-topic python,cli \
  --enable-wiki=false \
  --delete-branch-on-merge
# 用途に応じて: --template / --enable-discussions
```

topicsは、言語・フレームワーク・用途・対象から5〜10個にする。

## セキュリティ

```bash
gh api -X PATCH repos/O/R \
  -f 'security_and_analysis[secret_scanning][status]=enabled' \
  -f 'security_and_analysis[secret_scanning_push_protection][status]=enabled'
gh api -X PUT repos/O/R/vulnerability-alerts             # Dependabot alerts
gh api -X PUT repos/O/R/automated-security-fixes         # Dependabot security updates
gh api -X PUT repos/O/R/private-vulnerability-reporting  # OSSにするときだけ
```

secret scanningは、非公開のリポジトリでは有料プランでしか有効にできない。公開してから実行する。

## mainの保護（Ruleset）

`${CLAUDE_PLUGIN_ROOT}/templates/publish/ruleset-main.json` を入れる。既にあるときは、一覧でIDを調べてPUTで置き換える。

```bash
gh api -X POST repos/O/R/rulesets --input ruleset.json
gh api repos/O/R/rulesets -q '.[] | [.id, .name] | @tsv'
gh api -X PUT repos/O/R/rulesets/<ID> --input ruleset.json
```

- 一人で開発するなら承認数を0にする。自分のPRを自分でマージできるようにするためである
- `required_review_thread_resolution`：未解決のレビューのスレッドがあると、マージできない。AIのレビュアーの指摘も対象で、直すか、理由を書いてスレッドを閉じる
- `dismiss_stale_reviews_on_push`：承認の後にpushすると、承認が外れる
- 複数人なら、承認数を1以上にし、`.github/CODEOWNERS` で認証・課金・リリースの仕組みなどに持ち主を決めて、`require_code_owner_review` を `true` にする。botの承認は数えられない。一人のときは、自分で承認できないため必須にしない

入れると、管理者でもmainに直接pushできなくなる。変更は、ブランチとPRを経由する。入れる前にこのことを利用者に伝え、残りのコミットは先にmainへpushしておく。

## 公開する

```bash
gh repo edit O/R --visibility public --accept-visibility-change-consequences
```

取り消しても、公開していた間に複製・キャッシュされた内容は戻らない。必ず最後に、利用者がはっきり頼んだときだけ実行する。

## Release

```bash
git tag v0.1.0 && git push origin v0.1.0
gh release create v0.1.0 --title "v0.1.0" --notes-file notes.md
```

本文は、何ができるようになったかを利用者向けに段落で書く。コミットの一覧は貼らない。
