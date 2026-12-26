#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
scan="$root/scripts/publish/scan.sh"
audit="$root/scripts/publish/audit.sh"
work=$(tmpdir)
export GIT_CONFIG_GLOBAL="$work/gitconfig"
git config --global user.name t
git config --global user.email t@example.com
key() { printf 'AKIA%016d' "$1"; }
section() { awk -v h="## $1" 'index($0,"## ")==1{f=index($0,h)==1;next} f' <<<"$out"; }

repo="$work/r"
mkdir -p "$repo/設定"
cd "$repo" && git init -q .
echo "A=1" > "設定/.env"
echo memo > "作業メモ.md"
echo "$(key 1)" > "鍵 1.txt"
git add -A && git commit -qm add

group "名前が日本語のファイル"
out=$(bash "$audit" "$repo" 2>/dev/null)
it "the audit finds a tracked .env inside a folder with a Japanese name" 'grep -q "NG .env が追跡されている: 設定/.env" <<<"$out"'
it "the audit finds a working document with a Japanese name" 'grep -q "NG .*作業メモ.md" <<<"$out"'
out=$(bash "$scan" "$repo" 2>/dev/null)
it "the scan shows the file of a key by its readable name" 'section "鍵・トークンらしい文字列（現在" | grep -q "^鍵 1.txt:1:"'
git rm -qr . && echo x > README.md && git add -A && git commit -qm remove
out=$(bash "$scan" "$repo" 2>/dev/null)
it "the scan finds a deleted .env inside a folder with a Japanese name" 'section "消したが" | grep -qx "設定/.env"'
it "the scan finds a deleted working document with a Japanese name" 'section "消したが" | grep -qx "作業メモ.md"'

group "打ち切り"
for i in $(seq 1 25); do key "$i"; echo; done > keys.txt
git add -A && git commit -qm keys
out=$(bash "$scan" "$repo" 2>/dev/null)
it "the scan says how many matches it left out, so a cut list is not taken for the whole" \
  '[ "$(section "鍵・トークンらしい文字列（現在" | grep -c "^keys.txt:")" = 20 ] && section "鍵・トークンらしい文字列（現在" | grep -q "ほか 5 行"'
it "the scan adds no such line when everything fits" '! section "メールアドレス" | grep -q "ほか"'

group "大きいファイル"
head -c 6000000 /dev/zero > "big file.bin"; git add -A
out=$(bash "$audit" "$repo" 2>/dev/null)
it "the audit shows the whole name of a large file with a space in it" 'grep -q "大きいファイル: big file.bin (" <<<"$out"'

group "見落としやすい名前と書き方"
odd="$work/odd"
mkdir -p "$odd/q\"d" && cd "$odd" && git init -q .
echo "A=1" > "q\"d/.env"; echo x > 'a"b.pem'; echo "A=1" > .env
git add -A && git commit -qm add
out=$(bash "$audit" "$odd" 2>/dev/null)
it "the audit finds a tracked .env inside a folder whose name git would quote" 'grep -qF "q\"d/.env" <<<"$out"'
git mv .env .env.example && git rm -q 'a"b.pem' && git commit -qm change
out=$(bash "$scan" "$odd" 2>/dev/null)
it "the scan finds a deleted key file whose name git would quote" 'section "消したが" | grep -qxF "a\"b.pem"'
it "the scan finds a .env that was renamed to .env.example, because its contents stay in the history" 'section "消したが" | grep -qx ".env"'
printf '%s\n' 'password: hunter2hunter2' 'export API_KEY=abcdef1234567890zz' '  db_password: correct-horse-9 # x' '  - DB_PASSWORD=hunter3hunter3' 'ENV API_KEY=abcdef1234567890' 'aws_secret_access_key = wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY' > conf.yml
printf '%s\n' 'token: string' 'const token = getToken()' '  secret: config.secret,' 'API_KEY=$API_KEY' 'password: ${{ secrets.PASSWORD }}' 'PASSWORD=' 'token = settings.token_value' > code.txt
git add -A && git commit -qm conf
out=$(bash "$scan" "$odd" 2>/dev/null)
it "the scan finds a secret written without quotes, as in YAML, env, compose, Dockerfile, and AWS files" \
  '[ "$(section "引用符のない秘密らしい値（現在" | grep -c "^conf.yml:")" = 6 ]'
it "the scan does not take a type, a call, a reference to a variable, or an empty value for a secret" \
  '! section "引用符のない秘密らしい値（現在" | grep -q "^code.txt:"'
git rm -q conf.yml && git commit -qm gone
out=$(bash "$scan" "$odd" 2>/dev/null)
it "the scan still finds an unquoted secret in the history after the file is gone" \
  'section "引用符のない秘密らしい値（履歴" | grep -q "hunter2hunter2"'
for i in $(seq 1 30); do echo "token=settings.api_token"; done > a.py; key 7 > z.txt
git add -A && git commit -qm noise
out=$(bash "$scan" "$odd" 2>/dev/null)
it "many unquoted candidates do not push a real key out of the list, because each kind has its own limit" \
  'section "鍵・トークンらしい文字列（現在" | grep -q "^z.txt:1:" && section "引用符のない秘密らしい値（現在" | grep -q "ほか"'
it "the scan says that gitleaks did not run when it is not installed" \
  'command -v gitleaks >/dev/null 2>&1 || grep -q "gitleaks がない" <<<"$out"'

group "UTF-8 でない文字を含むファイル"
sjis="$work/sjis"
mkdir -p "$sjis" && cd "$sjis" && git init -q .
printf '\216\122\223\143,090-1234-5678\n' > members.csv
printf 'password="hunter2hunter2" # \226\173\224\324\n' > old.ini
git add -A && git commit -qm add
git rm -q old.ini && git commit -qm remove
utf8=""
for l in C.UTF-8 en_US.UTF-8; do
  if [ "$(printf '\343\201\202' | LC_ALL=$l wc -m 2>/dev/null | tr -d ' ')" = 1 ]; then utf8=$l; break; fi
done
out=$(LC_ALL=$utf8 bash "$scan" "$sjis" 2>/dev/null)
it "a UTF-8 locale is there for these cases, because in the C locale grep never takes the bytes for binary" '[ -n "$utf8" ]'
it "the scan finds a phone number in a Shift_JIS file, because a customer list saved by Excel is in that encoding and grep drops a line it takes for binary" \
  'export LC_ALL=C; section "実在しうる電話番号" | grep -aq "^members.csv:1:.*090-1234-5678"'
it "the scan finds a key in the history on a line that is not UTF-8 (not checked on macOS, whose regular expressions may stop at such bytes)" \
  'export LC_ALL=C; [ "$(uname)" = Darwin ] || section "鍵・トークンらしい文字列（履歴" | grep -aq "hunter2hunter2"'
cd "$root"

finish
