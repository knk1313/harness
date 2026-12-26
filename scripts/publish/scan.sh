#!/usr/bin/env bash
# 秘密情報・個人情報・見本データの検査（読み取りだけ）。追跡中のファイルと、コミット履歴の両方を見る。
# 使い方: scan.sh [リポジトリのパス]
# 出るのは「候補」。誤検出を含むので、1件ずつ中身を見て判断する。
set -u
cd "${1:-.}" || exit 2
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "git リポジトリではない" >&2; exit 2; }
EXCL=(':!*.lock' ':!package-lock.json' ':!*.min.js' ':!*.svg' ':!*.png' ':!*.jpg')
lim() { awk -v n="${1:-20}" 'NR <= n { print } END { if (NR > n) printf "（ほか %d 行。上限で切ったので、残りも見て判断する）\n", NR - n }'; }
git() { command git -c core.quotePath=false "$@"; }

echo "# 秘密情報・個人情報の検査"
echo
if command -v gitleaks >/dev/null; then
  echo "## gitleaks（履歴を含む）"
  gitleaks detect --no-banner --redact -v 2>&1 | grep -E 'RuleID|File|Commit|leaks found|no leaks' | lim 40
  echo
else
  echo "gitleaks がない。下の簡単な検査だけを行うので、公開する前に gitleaks も入れて動かす"
  echo
fi

KEYS='(AKIA[0-9A-Z]{16}|ghp_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{40,}|sk-(ant-|proj-)?[A-Za-z0-9_-]{20,}|xox[baprs]-[A-Za-z0-9-]{10,}|AIza[0-9A-Za-z_-]{35}|-----BEGIN [A-Z ]*PRIVATE KEY-----|(api[_-]?key|secret|token|password|passwd)["'\'' ]*[:=] *["'\''][^"'\'' ]{8,})'
V='[^][:space:]"'\''$<>(){},;[]'
NAME='^[+[:space:]]*(- +|(export|ENV|ARG) +)?[A-Za-z0-9_.-]*(api[_-]?key|secret|token|password|passwd)[A-Za-z0-9_-]*'
BARE="$NAME((=|: +)$V{8,}| +=[[:space:]]*$V{4,}[0-9]$V{3,})[[:space:]]*(#.*)?\$"
past() { git log -p --all -G"$1" --pretty=format:'commit %h %s' -i 2>/dev/null | grep -aE "^commit |^\+.*" | grep -aiE "^commit |$1" | grep -a -B1 -E '^\+' | lim 30 || true; }
echo "## 鍵・トークンらしい文字列（現在のファイル）"
git grep -nIiE "$KEYS" -- "${EXCL[@]}" | lim 20 || true
echo
echo "## 鍵・トークンらしい文字列（履歴。現在のファイルと重なるものも出る）"
past "$KEYS"
echo
echo "## 引用符のない秘密らしい値（現在のファイル。変数や型の名前の誤検出が混ざる）"
git grep -nIiE "$BARE" -- "${EXCL[@]}" | lim 20 || true
echo
echo "## 引用符のない秘密らしい値（履歴）"
past "$BARE"
echo
echo "## 消したが履歴に残るファイル（.env・鍵・作業用の文書など）"
git log --all --no-renames --diff-filter=D -z --name-only --pretty=format: | tr '\0' '\n' | sort -u | grep -iE '\.env$|\.env\.|\.pem$|\.key$|id_rsa|credentials|secret|PROGRESS|TODO|memo|メモ|作業|\.sqlite|\.db$' | grep -vE '\.env\.(example|sample)$' | lim 30 || true
echo
echo "## メールアドレス（現在のファイル。example.* と noreply は除く）"
git grep -nIhoE '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' -- "${EXCL[@]}" | sed 's/^[0-9]*://' | grep -viE '@(example\.(com|jp|org|net)|users\.noreply\.github\.com|noreply\.|anthropic\.com)' | sort | uniq -c | sort -rn | lim 20 || true
echo
echo "## 実在しうる電話番号（見本は 000-0000-0000 の形にする）"
LC_ALL=C git grep -nIE '(^|[^0-9])0[1-9]0?-?[0-9]{2,4}-[0-9]{3,4}([^0-9]|$)' -- "${EXCL[@]}" | LC_ALL=C grep -avE '000-0000|0000-0000' | lim 20 || true
echo
echo "## ローカルの絶対パス・ユーザー名"
git grep -nIE "/Users/[A-Za-z0-9_-]+|C:\\\\Users\\\\|/home/[a-z0-9_-]+/" -- "${EXCL[@]}" | lim 20 || true
echo
echo "## コミットの作者・コミッターのメールアドレス"
git log --all --format='%ae%n%ce' | sort | uniq -c | sort -rn
echo "  （個人のアドレスを出したくないなら、GitHub の noreply アドレスに切り替える。過去の分を変えるには履歴の書き換えが要る）"
