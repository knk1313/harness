#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
tpl="$root/templates/setup/settings.json"
template="$root/templates/setup/AGENTS.md"
repo="$root/AGENTS.md"

section() { awk -v h="## $2" '$0==h{f=1;next} /^## /{f=0} f' "$1"; }

git_subcommands() {
  jq -r ".permissions.$1[]|select(startswith(\"Bash(git \"))|sub(\"^Bash\\\\(git \";\"\")|split(\" \")[0]" "$tpl" | sort -u
}

group "Git の節と settings.json"
for layer in allow ask; do
  for sub in $(git_subcommands $layer); do
    it "the Git section names git $sub, which settings.json puts in $layer" 'section "$template" Git | grep -q "\`$sub\`"'
  done
done
for sub in push fetch pull reset rebase merge clean submodule gh; do
  it "the Git section names $sub among the commands the permission mode decides" 'section "$template" Git | grep "^- Left to the permission mode" | grep -q "\`$sub\`"'
done
it "the Git section keeps merging a PR behind a human" 'section "$template" Git | grep -q "Do not merge a PR unless"'
it "the setup procedure explains what each permission mode does with a command no rule names, and that project settings cannot choose auto" \
  'grep -q "Manual" "$root/commands/setup.md" && grep -q "claude --permission-mode auto" "$root/commands/setup.md" && grep -q "defaultMode" "$root/commands/setup.md"'
it "the Git section says the settings win over the text" 'section "$template" Git | grep -q "settings win"'
it "the Git section does not tell the AI to avoid git altogether" '! grep -q "Do not operate git" "$template"'
it "the Git section keeps push and PR creation behind a human" 'section "$template" Git | grep -q "unless a human asks"'

group "Permissions の節"
for limit in bypassPermissions "git -C" untrusted head "/usr/bin/python3" ".env.local" sandbox "Write and Edit" Windows WSL2 "run alone" ".env.example" "git switch -qf" "~/.npm" supabase; do
  it "the Permissions section names the limit: $limit" 'section "$template" Permissions | grep -q "$limit"'
done

group "Conventions の節"
it "the Conventions section requires Japanese commit messages" 'section "$template" Conventions | grep -q "Japanese"'
for name in Git Conventions; do
  it "the repository AGENTS.md has the same $name section as the template" \
    '[ "$(section "$template" $name)" = "$(section "$repo" $name)" ]'
done

group "文書全体"
it "every Markdown file stays within 10,000 characters" \
  '[ -z "$(find "$root" -name "*.md" -not -path "*/.git/*" -print0 | xargs -0 wc -m | awk "\$2!=\"total\" && \$1>10000")" ]'
for readme in README.md README.en.md; do
  it "every folder in the $readme layout table holds a tracked file, so the README describes no empty placeholder" '
    miss=""
    for d in $(grep -oE "^\| \`[a-z]+/\`" "$root/$readme" | grep -oE "[a-z]+/"); do
      [ -n "$(cd "$root" && git ls-files "$d" | grep -v "/\.gitkeep$")" ] || miss="$miss $d"
    done
    [ -z "$miss" ] || { echo "empty:$miss" >&2; false; }'
done
intro() { awk 'NF && !/^#/ && !/^\[/ {print; exit}' "$1"; }
it "the README intros and plugin descriptions name skills or hooks among the contents only when the repository has them" '
  says=$( { intro "$root/README.md"; intro "$root/README.en.md"; jq -r "..|.description? // empty" "$root"/.claude-plugin/*.json; } )
  bad=""
  [ -d "$root/skills" ] || ! grep -qiE "skill|スキル" <<<"$says" || bad="$bad skills"
  [ -n "$(cd "$root" && git ls-files hooks | grep -v "\.gitkeep$")" ] || ! grep -qiE "hook" <<<"$says" || bad="$bad hooks"
  [ -z "$bad" ] || { echo "names:$bad" >&2; false; }'
it "the setup procedure tells the user which rules it removes and where that list lives" \
  'grep -q -- "- layer rule" "$root/commands/setup.md" && grep -q "retired.json" "$root/commands/setup.md" && grep -q -- "--keep" "$root/commands/setup.md"'
it "README.md and README.en.md link to each other" \
  'grep -q "README.en.md" "$root/README.md" && grep -q "(README.md)" "$root/README.en.md"'
it "the setup procedure tells the user to open the repository once and trust it" \
  'grep -qi "trust it" "$root/commands/setup.md"'

finish
