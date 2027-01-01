#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
run="$root/scripts/check/run.sh"
doc="$root/commands/check.md"
work=$(tmpdir)
export HOME="$work/home"
mkdir -p "$HOME/.claude"

newrepo() {
  rm -rf "$work/r"
  mkdir -p "$work/r/.claude"
  { printf '# repo\n\n## Commands\n\n| Purpose | Command |\n| --- | --- |\n'; [ $# -gt 0 ] && printf '%s\n' "$@"; } > "$work/r/AGENTS.md"
  echo "$work/r"
}
check() { out=$(bash "$run" "$@" 2>&1); code=$?; }
has() { printf '%s\n' "$out" | grep -qxF -- "$1"; }
line() { printf '%s\t' "$@" | sed 's/	$//'; }

group "表を読む場所"
repo=$(newrepo); printf '# x\n\n## Setup\n\n| Purpose | Command |\n| --- | --- |\n| Tests | `false` |\n\n## Commands\n\nWork from the root.\n\n| Purpose | Command |\n| --- | --- |\n| Tests | `true` |\n\n| Purpose | Command |\n| --- | --- |\n| Lint | `false` |\n\n## Other\n\n| Purpose | Command |\n| --- | --- |\n| Build | `false` |\n' > "$repo/AGENTS.md"
check "$repo"
it "it runs only the first table of the Commands section of AGENTS.md" '[ "$code" = 0 ] && has "1 passed, 0 failed, 0 skipped"'
printf '## コマンド\n\n| 目的 | コマンド |\n| --- | --- |\n| テスト | `true` |\n' > "$repo/AGENTS.md"
check "$repo"
it "it reads a section headed コマンド" '[ "$code" = 0 ] && has "$(line ok テスト true)"'
printf '## Commands\r\n\r\n| Purpose | Command |\r\n| --- | --- |\r\n| Tests | `true` |\r\n' > "$repo/AGENTS.md"
check "$repo"
it "it reads a file with CRLF line endings" '[ "$code" = 0 ] && has "$(line ok Tests true)"'
printf '## Commands\n\n```text\n| Purpose | Command |\n| --- | --- |\n| Tests | `false` |\n```\n\n| Purpose | Command |\n| --- | --- |\n| Tests | `true` |\n' > "$repo/AGENTS.md"
check "$repo"
it "it ignores a table inside a code fence" '[ "$code" = 0 ] && has "1 passed, 0 failed, 0 skipped"'
rm "$repo/AGENTS.md"
printf '## Commands\n\n| Purpose | Command |\n| --- | --- |\n| Tests | `true` |\n' > "$repo/CLAUDE.md"
cp "$repo/CLAUDE.md" "$repo/.claude/CLAUDE.md"
check "$repo"
it "without AGENTS.md, it says so, does not fall back to CLAUDE.md, and exits 2" '[ "$code" = 2 ] && echo "$out" | grep -q "AGENTS.md" && ! echo "$out" | grep -q "^ok"'
printf '# x\n' > "$repo/AGENTS.md"
check "$repo"
it "without a table under Commands, it says so and exits 2" '[ "$code" = 2 ] && echo "$out" | grep -q "Commands"'
check "$work/none"
it "it exits 2 for a directory that does not exist" '[ "$code" = 2 ]'
check --nope "$repo"
it "it exits 2 for an unknown option" '[ "$code" = 2 ]'
repo=$(newrepo '| Tests | `true` |')
out=$(cd "$repo" && bash "$run" 2>&1); code=$?
it "without a path, it checks the current directory" '[ "$code" = 0 ] && has "$(line ok Tests true)"'

group "列の見分け方"
repo=$(newrepo); mkdir "$repo/web"
printf '## コマンド\n\n| 作業 | 場所 | コマンド |\n| --- | --- | --- |\n| webのテスト | `web/` | `[ ! -e AGENTS.md ]` |\n| DBのテスト | ルート | `[ -e AGENTS.md ]` |\n| APIのテスト | `api/` | `true` |\n' > "$repo/AGENTS.md"
check "$repo"
it "it finds the command by the header, not by position, and runs it in the directory written in code in the place column; a place in prose means the root" \
  'has "$(line ok webのテスト "cd web/ && [ ! -e AGENTS.md ]")" && has "$(line ok DBのテスト "[ -e AGENTS.md ]")"'
it "it skips a command whose directory does not exist, because running it at the root would give a wrong result" \
  'has "$(line skip APIのテスト "cd api/ && true" "(no directory: api/)")" && has "2 passed, 0 failed, 1 skipped"'
printf '## Commands\n\n| Purpose | Command | Directory |\n| --- | --- | --- |\n| Tests | `[ ! -e AGENTS.md ]` | `web/` |\n' > "$repo/AGENTS.md"
check "$repo"
it "the place column may also come after the command" 'has "1 passed, 0 failed, 0 skipped"'
printf '## コマンド\n\n| コマンド | 用途 | 実行する場所 |\n| --- | --- | --- |\n| `true` | `docs/` の形を検査する | リポジトリのルート |\n| `echo lint` | 決まりを守っているかを調べる | リポジトリのルート |\n| `false` | 開発サーバー | リポジトリのルート |\n' > "$repo/AGENTS.md"
check "$repo"
it "when the command comes first, it runs the command and not the paths in the description, and a check named only in the command counts too" \
  '[ "$out" = "$(line ok "\`docs/\` の形を検査する" true; echo; line ok 決まりを守っているかを調べる "echo lint"; echo; echo "2 passed, 0 failed, 0 skipped")" ]'
printf '## Commands\n\n| Task | How |\n| --- | --- |\n| Tests | `true` |\n' > "$repo/AGENTS.md"
check "$repo"
it "without a header it knows, it takes the first column as the purpose and the second as the command" 'has "$(line ok Tests true)"'

repo=$(newrepo); mkdir "$repo/web"
table='| Purpose | Command |\n| --- | --- |\n| Tests | `[ ! -e AGENTS.md ]` |\n| Scripts test (run at the repository root) | `[ -e AGENTS.md ]` |\n'
for s in 'All commands run in `web/`.' 'Run these in `web/` (Vite).' 'どれも`web/`で実行する。' 'すべて `web/` の中で実行する。'; do
  printf "## Commands\n\n%s\n\n$table" "$s" > "$repo/AGENTS.md"
  check "$repo"
  it "without a place column, it runs the commands in the directory that the sentence before the table gives, except a row whose purpose says the root: $s" \
    'has "$(line ok Tests "cd web/ && [ ! -e AGENTS.md ]")" && has "$(line ok "Scripts test (run at the repository root)" "[ -e AGENTS.md ]")"'
done
for s in 'Work from the repository root. The package is in `web/`.' 'リポジトリのルートで実行する。画面（`web/`）も同じ場所にある。' 'サーバーは `api/`、画面は `web/` で行う。'; do
  printf '## Commands\n\n%s\n\n| Purpose | Command |\n| --- | --- |\n| Tests | `[ -e AGENTS.md ]` |\n' "$s" > "$repo/AGENTS.md"
  check "$repo"
  it "a directory that the sentence only mentions does not move the commands from the root: $s" 'has "$(line ok Tests "[ -e AGENTS.md ]")"'
done
printf '## Commands\n\nRun these in `web/`.\n\n| Purpose | Directory | Command |\n| --- | --- | --- |\n| Tests | the root | `[ -e AGENTS.md ]` |\n' > "$repo/AGENTS.md"
check "$repo"
it "a place column wins over the sentence before the table" 'has "$(line ok Tests "[ -e AGENTS.md ]")"'
printf '## Commands\n\nRun these in `gone/`.\n\n| Purpose | Command |\n| --- | --- |\n| Tests | `true` |\n' > "$repo/AGENTS.md"
check "$repo"
it "it skips the command when the directory in the sentence does not exist" 'has "$(line skip Tests "cd gone/ && true" "(no directory: gone/)")"'

group "検査とみなす行"
for p in "Tests" "Unit test" "LINT" "Type check" "Typecheck" "Script syntax" "JSON validity" "Plugin validation" "Validate" "Checks" "Build (includes type check)" "テスト" "型の確認" "構文" "lintと検査" "ビルド" "プラグインの検証" "設定のJSONが読めるかの確認"; do
  repo=$(newrepo "| $p | \`true\` |")
  check "$repo"
  it "it runs a row whose purpose is: $p" 'has "$(line ok "$p" true)"'
done
for p in "Install" "Run" "Dev server" "Format" "Try the commands" "Verify" "Deploy the latest" "Contest entry" "Checkout" "Rebuild cache" "Prototype" "起動" "動作の確認" "Run from \`build/\`"; do
  repo=$(newrepo "| $p | \`false\` |")
  check "$repo"
  it "it does not run or report a row whose purpose is only: $p (words are matched whole, and ambiguous words such as Verify and 確認 alone, and words inside code, are left out)" \
    '[ "$code" = 2 ] && [ "$out" = "$(printf "検査の行がない: %s\n0 passed, 0 failed, 0 skipped" "$repo/AGENTS.md")" ]'
done

group "コマンドの取り出し"
repo=$(newrepo '| Tests | `printf "a\n" \| grep -q a` |')
check "$repo"
it "it turns an escaped pipe back into a pipe" 'has "$(line ok Tests "printf \"a\\n\" | grep -q a")"'
repo=$(newrepo '| Lint | `true` and then `false` |')
check "$repo"
it "it runs several code spans in one cell as separate checks, in order" \
  '[ "$(printf "%s\n" "$out" | sed -n "1p;2p")" = "$(line ok Lint true; echo; line FAIL Lint false "(exit 1)")" ]'
repo=$(newrepo '| Tests | ``echo `echo x` `` |')
check --list "$repo"
it "it reads a double-backtick code span that contains backticks" 'has "$(line run Tests "echo \`echo x\`")"'
repo=$(newrepo '| Tests | Run `false` in a browser |' '| Build |  |')
check "$repo"
it "it skips a cell that starts with prose as not a command, even when it contains code" \
  'has "$(line skip Tests "Run \`false\` in a browser" "(not a command)")" && has "$(line skip Build "" "(not a command)")" && has "0 passed, 0 failed, 2 skipped"'

group "実在しないコマンドを飛ばす"
repo=$(newrepo '| Tests | `no-such-tool-xyz --all` |' '| Lint | `./scripts/none.sh` |')
check "$repo"
it "it skips a command whose first word is neither on PATH nor in the repository" \
  'has "$(line skip Tests "no-such-tool-xyz --all" "(not found: no-such-tool-xyz)")" && has "$(line skip Lint ./scripts/none.sh "(not found: ./scripts/none.sh)")"'
it "it exits 2 when every check is skipped, so that no checks never looks like success" '[ "$code" = 2 ]'
repo=$(newrepo '| Tests | `./t.sh` |')
printf '#!/bin/sh\nexit 0\n' > "$repo/t.sh"; chmod +x "$repo/t.sh"
check "$repo"
it "it runs a script that exists in the repository" 'has "$(line ok Tests ./t.sh)"'
repo=$(newrepo '| Syntax | `for f in a; do true; done` |' '| Lint | `if true; then true; fi` |' '| Tests | `A=1 true` |' '| Check | `(true)` |' '| Build | `! false` |')
check "$repo"
it "it runs shell syntax and VAR=value without judging whether the first word exists" 'has "5 passed, 0 failed, 0 skipped"'

repo=$(newrepo '| Lint | `true` (needs `web/node_modules` and `data.json`) |'); mkdir -p "$repo/web/node_modules"; echo '{}' > "$repo/data.json"
check "$repo"
it "it skips a directory or a file that cannot be executed, because a path mentioned next to a command is not a failed check; a name without a slash is looked up on PATH only, as the shell does" \
  'has "$(line skip Lint web/node_modules "(not a command: web/node_modules)")" && has "$(line skip Lint data.json "(not found: data.json)")" && has "1 passed, 0 failed, 2 skipped"'
repo=$(newrepo '| Lint | `true <文書のパス>` |' '| Check | `true plugins/<name>` |' '| Tests | `cat <AGENTS.md >/dev/null` |' '| Build | `cat < AGENTS.md \| cat > /dev/null` |')
check "$repo"
it "it skips a command with a <placeholder> that a human has to fill, and still runs redirections" \
  'has "$(line skip Lint "true <文書のパス>" "(needs a value: <文書のパス>)")" && has "$(line skip Check "true plugins/<name>" "(needs a value: <name>)")" && has "2 passed, 0 failed, 2 skipped"'

group "package.json にないスクリプトを飛ばす"
fake="$work/bin"; mkdir -p "$fake"
for t in npm pnpm yarn; do printf '#!/bin/sh\nexit 0\n' > "$fake/$t"; chmod +x "$fake/$t"; done
oldpath=$PATH; PATH="$fake:$PATH"
repo=$(newrepo '| Tests | `npm test` |' '| Lint | `npm run lint` |' '| Type check | `npm run types -- --noEmit` |' '| Build | `pnpm build` |' '| Check | `yarn check:all` |' '| Syntax | `yarn run syntax` |')
echo '{"scripts":{}}' > "$repo/package.json"
check "$repo"
it "it skips npm test, npm run X, pnpm X, yarn X, and yarn run X when package.json lacks the script" \
  'has "$(line skip Tests "npm test" "(no script: test)")" && has "$(line skip Lint "npm run lint" "(no script: lint)")" && has "0 passed, 0 failed, 6 skipped"'
echo '{"scripts":{"test":"x","lint":"x","types":"x","build":"x","check:all":"x","syntax":"x"}}' > "$repo/package.json"
check "$repo"
it "it runs them when the script exists" 'has "6 passed, 0 failed, 0 skipped"'
rm "$repo/package.json"
check "$repo"
it "without package.json, it skips them as missing scripts" 'has "0 passed, 0 failed, 6 skipped"'
echo '{broken' > "$repo/package.json"
check "$repo"
it "with a broken package.json, it runs the command so the package manager reports the error instead of being skipped" 'has "6 passed, 0 failed, 0 skipped"'
repo=$(newrepo '| Tests | `yarn why react` |' '| Lint | `yarn eslint .` |' '| Check | `pnpm audit` |' '| Build | `pnpm -r build` |' '| Type check | `npm run types --workspaces` |')
echo '{}' > "$repo/package.json"
mkdir -p "$repo/node_modules/.bin"; : > "$repo/node_modules/.bin/eslint"
check "$repo"
it "it does not call a package manager subcommand, a local binary, or a workspace or flag form a missing script, because package.json cannot decide them" \
  'has "5 passed, 0 failed, 0 skipped"'
repo=$(newrepo '| Preview the build | `npm run preview` |' '| 変更を監視してビルド | `npm run watch` |' '| Tests | `yarn test:watch` |' '| Check | `npm start` |' '| Build | `npm run build -- --watch` |')
echo '{"scripts":{"preview":"x","watch":"x","test:watch":"x","start":"x","build":"x"}}' > "$repo/package.json"
check "$repo"
it "it skips a script that keeps running until someone stops it (dev, start, serve, preview, watch, or --watch), because the whole run would never end" \
  'has "$(line skip "Preview the build" "npm run preview" "(does not end: preview)")" && has "0 passed, 0 failed, 5 skipped"'
repo=$(newrepo '| Tests | `npm run check:preview-links` |' '| Lint | `npm run lint -- --no-watch` |')
echo '{"scripts":{"check:preview-links":"x","lint":"x"}}' > "$repo/package.json"
check "$repo"
it "it matches those names whole, so check:preview-links and --no-watch still run" 'has "2 passed, 0 failed, 0 skipped"'
PATH=$oldpath

group "権限で止まるコマンドを飛ばす"
repo=$(newrepo '| Tests | `rm -f marker` |' '| Lint | `true && rm marker` |' '| Check | `true; bash -c true` |' '| Build | `true \|\| sudo true` |' '| Syntax | `true \| env` |' '| Type check | `true & rm marker` |')
: > "$repo/marker"
check "$repo"
it "it skips a command when any part split by && || ; | or & matches a deny or ask rule of the template or of skip.json, and names the rule" \
  'has "$(line skip Tests "rm -f marker" "(needs approval: Bash(rm *))")" && has "$(line skip Lint "true && rm marker" "(needs approval: Bash(rm *))")" && has "$(line skip Check "true; bash -c true" "(needs approval: Bash(bash -c *))")" && has "0 passed, 0 failed, 6 skipped"'
it "Bash(x *) also matches x alone" 'has "$(line skip Syntax "true | env" "(needs approval: Bash(env *))")"'
it "a skipped command does not run at all" '[ -e "$repo/marker" ]'
repo=$(newrepo '| Tests | `for f in marker; do rm "$f"; done` |' '| Lint | `if true; then rm marker; fi` |' '| Check | `(rm marker)` |' '| Build | `{ rm marker; }` |' '| Syntax | `A=1 rm marker` |')
: > "$repo/marker"
check "$repo"
it "it looks past shell keywords, ( {, and VAR=value in front of a part, so they are not a way around the rules" \
  'has "0 passed, 0 failed, 5 skipped" && [ -e "$repo/marker" ]'
repo=$(newrepo '| Tests | `touch marker` |' '| Lint | `echo lint` |' '| Check | `true a?c` |' '| Build | `true [x]` |')
echo '{"permissions":{"ask":["Bash(touch:*)","Bash(true a?c)"],"deny":["Bash(echo lint)","Bash(true [x])","Read(**/.env)"]}}' > "$repo/.claude/settings.json"
check "$repo"
it "it also applies the deny and ask rules of the repository, including the x:* form, exact rules, and ? [ taken literally" \
  'has "0 passed, 0 failed, 4 skipped" && [ ! -e "$repo/marker" ]'
repo=$(newrepo '| Tests | `true` |')
echo '{"permissions":{"ask":["Bash"]}}' > "$repo/.claude/settings.json"
check "$repo"
it "a bare Bash rule stops every command" 'has "0 passed, 0 failed, 1 skipped"'
echo '{"permissions":{"allow":["Bash(true)"]}}' > "$repo/.claude/settings.json"
check "$repo"
it "an allow rule does not stop a command" 'has "1 passed, 0 failed, 0 skipped"'
echo '{broken' > "$repo/.claude/settings.json"
check "$repo"
it "when the settings of the repository cannot be read, it runs nothing and exits 2" '[ "$code" = 2 ] && ! echo "$out" | grep -q "^ok"'
repo=$(newrepo '| Tests | `echo $(touch a)` |' '| Lint | ``echo `touch b` `` |' '| Check | `bash t.sh` |')
echo '{"permissions":{"deny":["Bash(touch *)"]}}' > "$repo/.claude/settings.json"
echo 'touch c' > "$repo/t.sh"
check "$repo"
it "it looks inside \$(...) and backticks" '[ ! -e "$repo/a" ] && [ ! -e "$repo/b" ]'
it "limit: it does not look inside the scripts a command runs; the sandbox of the caller is what confines those" '[ -e "$repo/c" ]'

repo=$(newrepo '| Tests | `timeout 5 rm marker` |' '| Lint | `echo marker \| xargs rm` |' '| Check | `nohup rm marker` |' '| Build | `time -p rm marker` |' '| Syntax | `stdbuf -oL nice rm marker` |' '| Type check | `case a in a) rm marker;; esac` |')
: > "$repo/marker"
check "$repo"
it "it looks past wrappers such as timeout, xargs, nohup, time, nice, and stdbuf, and into case branches" \
  'has "0 passed, 0 failed, 6 skipped" && [ -e "$repo/marker" ]'
repo=$(newrepo '| Tests | `touch local` |' '| Lint | `touch user` |' '| Check | `nice true` |')
echo '{"permissions":{"deny":["Bash(touch local)"]}}' > "$repo/.claude/settings.local.json"
echo '{"permissions":{"ask":["Bash(touch user)"]}}' > "$HOME/.claude/settings.json"
check "$repo"
it "it also applies the local settings of the repository and the settings of the user" \
  'has "1 passed, 0 failed, 2 skipped" && [ ! -e "$repo/local" ] && [ ! -e "$repo/user" ]'
rm "$HOME/.claude/settings.json"
repo=$(newrepo '| Tests | `true "a;rm b"` |' '| Lint | `/usr/bin/touch marker` |')
echo '{"permissions":{"deny":["Bash(touch *)"]}}' > "$repo/.claude/settings.json"
check "$repo"
it "limit: it splits without reading quotes, so a separator inside quotes can skip a harmless command" 'has "$(line skip Tests "true \"a;rm b\"" "(needs approval: Bash(rm *))")"'
it "limit: a rule matches only the spelling it is written in, so a full path gets past it" '[ -e "$repo/marker" ]'

skiplist="$root/scripts/check/skip.json"
it "skip.json holds only ask rules, and none the template still has, so each rule lives in one place" \
  'jq -e --slurpfile t "$root/templates/setup/settings.json" "(.permissions | keys) == [\"ask\"] and (.permissions.ask - (.permissions.ask - (\$t[0].permissions | [.[][]])) == [])" "$skiplist" >/dev/null'
older='["kill *","killall *","pkill *","open *","curl *","wget *","export *","pnpm *","yarn *","bun test *--preload*"]'
spellings='["python -m pip install *","python3 -m pip install *","uv pip install *"]'
it "skip.json holds every ask rule the template retired, except the older ones that checks may run, and other spellings of pip install that the template never had, so dropping an ask never lets the runner start that command unseen" \
  'jq -e --argjson older "$older" --argjson spellings "$spellings" --slurpfile r "$root/templates/setup/retired.json" "def rules: map(\"Bash(\" + . + \")\"); (.permissions.ask | sort) == (\$r[0].permissions.ask - (\$older | rules) + (\$spellings | rules) | sort)" "$skiplist" >/dev/null'
for c in "rm x" "mv a b" "git push origin x" "git pull" "git reset --hard" "git clean -fd" "gh pr merge 1" "docker rm x" "npm install" "pip install x" "uv pip install x" "python -m pip install x" "python3 -m pip install x" "yarn" "brew install x"; do
  repo=$(newrepo "| Tests | \`$c\` |")
  fakebin="$work/skipbin"; mkdir -p "$fakebin"
  for t in gh docker pip uv python python3 yarn brew npm; do printf '#!/bin/sh\nexit 0\n' > "$fakebin/$t"; chmod +x "$fakebin/$t"; done
  oldpath=$PATH; PATH="$fakebin:$PATH"; check "$repo"; PATH=$oldpath
  it "it skips $c although the template leaves it to the permission mode, because the runner starts it itself and neither a human nor the classifier would see it" \
    'has "0 passed, 0 failed, 1 skipped" && echo "$out" | grep -q "needs approval"'
done

repo=$(newrepo '| Tests | `true` (dev dependencies: `uv pip install -r requirements-dev.txt`) |')
fakebin="$work/uvbin"; mkdir -p "$fakebin"
printf '#!/bin/sh\ntouch installed\nexit 2\n' > "$fakebin/uv"; chmod +x "$fakebin/uv"
oldpath=$PATH; PATH="$fakebin:$PATH"; check "$repo"; PATH=$oldpath
it "it does not install, or report as a failed check, the dependencies that a note after a check names" \
  '[ "$code" = 0 ] && has "1 passed, 0 failed, 1 skipped" && [ ! -e "$repo/installed" ]'

group "実行と出力"
repo=$(newrepo '| Tests | `false` |' '| Lint | `[ -f AGENTS.md ]` |' '| Build | `exit 3` |' '| Check | `no-such-tool-xyz` |')
check "$repo"
it "it runs at the repository root in table order, keeps going after a failure, and prints one line per check with the exit code of a failed one" \
  '[ "$out" = "$(line FAIL Tests false "(exit 1)"; echo; line ok Lint "[ -f AGENTS.md ]"; echo; line FAIL Build "exit 3" "(exit 3)"; echo; line skip Check no-such-tool-xyz "(not found: no-such-tool-xyz)"; echo; echo "1 passed, 2 failed, 1 skipped")" ]'
it "it exits 1 when any check fails" '[ "$code" = 1 ]'
repo=$(newrepo '| Tests | `false \| cat` |')
check "$repo"
it "it fails a pipeline whose first command fails" '[ "$code" = 1 ] && has "0 passed, 1 failed, 0 skipped"'
repo=$(newrepo '| Deploy to test | `touch a` |' '| テスト環境へのデプロイ | `touch b` |' '| 雛型の生成 | `touch c` |' '| 型検査 | `true` |')
check "$repo"
it "it leaves out rows that deploy, publish, release, or install, and 雛型, even when their purpose also names a check" \
  'has "1 passed, 0 failed, 0 skipped" && [ ! -e "$repo/a" ] && [ ! -e "$repo/b" ] && [ ! -e "$repo/c" ]'
repo=$(newrepo '| Tests | `for c in true false true; do "$c"; done` |')
check "$repo"
it "it fails a loop in which one item fails, even when the last item succeeds" '[ "$code" = 1 ] && has "0 passed, 1 failed, 0 skipped"'
repo=$(newrepo '| Tests | `for i in $(seq 1 50); do echo "line$i"; done; echo err >&2; false` |' '| Lint | `echo quiet` |')
check "$repo"
it "for a failed check only, it prints the last 40 lines of stdout and stderr, indented" \
  'has "    line12" && ! has "    line11" && has "    err" && ! has "    quiet" && ! has "quiet"'
repo=$(newrepo '| Tests | `cat` |')
out=$(echo leaked | bash "$run" "$repo" 2>&1); code=$?
it "it gives each check an empty standard input" '[ "$code" = 0 ] && ! echo "$out" | grep -q "^leaked"'
repo=$(newrepo '| Tests | `cd .claude && false` |' '| Lint | `[ -f AGENTS.md ]` |')
check "$repo"
it "each check runs in its own shell" 'has "$(line ok Lint "[ -f AGENTS.md ]")"'
repo=$(newrepo '| Tests | `true` |' '| Lint | `false` |')
mkdir "$work/tmp"
before=$(cd "$repo" && find . | sort; cat AGENTS.md)
TMPDIR="$work/tmp" bash "$run" "$repo" >/dev/null 2>&1
it "it writes nothing in the repository" '[ "$(cd "$repo" && find . | sort; cat AGENTS.md)" = "$before" ]'
it "it leaves no temporary file behind" '[ -z "$(ls -A "$work/tmp")" ]'

group "--list"
repo=$(newrepo '| Tests | `touch marker` |' '| Lint | `rm x` |')
check --list "$repo"
it "with --list, it prints what would run and what would be skipped, and runs nothing" \
  '[ "$code" = 0 ] && [ "$out" = "$(line run Tests "touch marker"; echo; line skip Lint "rm x" "(needs approval: Bash(rm *))"; echo; echo "1 to run, 1 skipped")" ] && [ ! -e "$repo/marker" ]'
repo=$(newrepo '| Lint | `rm x` |')
check "$repo" --list
it "with --list, it exits 2 when nothing would run" '[ "$code" = 2 ]'

group "コマンドの手順"
it "the command has a description and an argument hint" 'grep -q "^description: ." "$doc" && grep -q "^argument-hint: " "$doc"'
it "the command talks to the user in Japanese" 'grep -q "Talk to the user in Japanese\." "$doc"'
it "the command runs the script of the plugin" 'grep -qF "bash \${CLAUDE_PLUGIN_ROOT}/scripts/check/run.sh <repository path>" "$doc"'
it "the command forbids adding, choosing, or rephrasing commands" 'grep -q "Do not add, pick, or rephrase" "$doc"'
it "the command asks for approval before fixing a failure and forbids weakening a check" 'grep -q "approval" "$doc" && grep -q "Never weaken a check" "$doc"'
it "the command proposes a table row when the exit code is 2" 'grep -q "exit code is 2.*row" "$doc"'
it "both READMEs list /harness:check as the first command" \
  '(for f in README.md README.en.md; do [ "$(grep -m1 "^| \`/harness:" "$root/$f" | cut -d"\`" -f2)" = /harness:check ] || exit 1; done)'

finish
