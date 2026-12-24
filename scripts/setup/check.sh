#!/usr/bin/env bash
# 開発の土台になるファイルが揃っているかを調べる（読み取りだけ）。
# 使い方: check.sh [リポジトリのパス]
# 出力: 1行に1項目。「有無<TAB>パス<TAB>補足」。有無は have / missing / skip / info（info は言語・git・公開の参考の情報で、パスの欄に項目の名前が入る）。
set -u
merge="$(cd "$(dirname "$0")" && pwd)/merge-settings.sh"
cd "${1:-.}" || { echo "ディレクトリがない: ${1:-.}" >&2; exit 2; }

row() { printf '%s\t%s\t%s\n' "$1" "$2" "${3:-}"; }
chk() { if [ -e "$1" ]; then row have "$1" "${2:-}"; else row missing "$1" "${2:-}"; fi; }

# 言語の推定
langs=""
[ -f package.json ] || ls */package.json >/dev/null 2>&1 && langs="$langs node"
{ [ -f requirements.txt ] || [ -f pyproject.toml ] || ls */requirements.txt >/dev/null 2>&1 || ls */pyproject.toml >/dev/null 2>&1; } && langs="$langs python"
row info "言語" "${langs:- 不明}"
row info "git" "$(git rev-parse --is-inside-work-tree >/dev/null 2>&1 && echo あり || echo なし)"
vis=$(gh repo view --json visibility -q .visibility 2>/dev/null || true)
row info "公開" "${vis:-GitHub にない（または gh 未ログイン）}"

chk .gitignore
if git grep -qE 'os\.environ|process\.env|getenv|import\.meta\.env' -- ':!*.md' ':!*.sh' ':!*.lock' 2>/dev/null; then
  chk .env.example "コードが環境変数を読んでいる"
else row skip .env.example "環境変数を読むコードが見つからない"; fi
chk README.md
chk AGENTS.md
if [ ! -e CLAUDE.md ] && [ -e .claude/CLAUDE.md ]; then row have .claude/CLAUDE.md; else chk CLAUDE.md; fi
if [ ! -f .claude/settings.json ]; then row missing .claude/settings.json
elif ! rules=$(bash "$merge" . 2>/dev/null); then row missing .claude/settings.json "読めない、または形が違う"
else
  add=$(grep -c '^+ ' <<<"$rules")
  drop=$(grep -c '^- ' <<<"$rules")
  if [ "$add" -gt 0 ]; then row missing .claude/settings.json "足りないルールと sandbox の値が ${add} 件"
  elif [ "$drop" -gt 0 ]; then row have .claude/settings.json "古いひな型のルールが ${drop} 件残っている"
  else row have .claude/settings.json; fi
fi
if ls .github/ISSUE_TEMPLATE/*.md >/dev/null 2>&1; then row have .github/ISSUE_TEMPLATE/ "$(ls .github/ISSUE_TEMPLATE | tr '\n' ' ')"
else row missing .github/ISSUE_TEMPLATE/; fi
chk .github/pull_request_template.md
chk docs/PRODUCT.md "setup では作らない。product-doc スキルで作る"
exit 0
