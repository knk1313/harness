#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
hook="$root/templates/setup/hooks/no-shell-write.sh"
work=$(tmpdir)
mkdir -p "$work"

run() {
  jq -n --arg c "$1" '{tool_name:"Bash",tool_input:{command:$c}}' | bash "$hook" >/dev/null 2>"$work/err"
  echo $?
}
blocks() { [ "$(run "$1")" = 2 ]; }
allows() { [ "$(run "$1")" = 0 ]; }

nl='
'

group "heredoc でファイルを書く形を止める"
it "it blocks cat > file <<'EOF'" 'blocks "cat > notes.md <<'"'"'EOF'"'"'${nl}hello${nl}EOF"'
it "it blocks cat <<EOF > file, with the redirect after the heredoc word" 'blocks "cat <<EOF > out.txt${nl}x${nl}EOF"'
it "it blocks a heredoc with a double-quoted delimiter" 'blocks "cat <<\"EOF\" > out.txt${nl}x${nl}EOF"'
it "it blocks a <<- heredoc whose closing delimiter is indented with tabs" 'blocks "cat <<-EOF > out.txt${nl}	x${nl}	EOF"'
it "it blocks a heredoc after cd &&" 'blocks "cd sub && cat > a.txt <<EOF${nl}x${nl}EOF"'
it "it blocks a heredoc with a backslash-escaped delimiter, and skips its body" \
  'blocks "cat <<\\EOF > out.txt${nl}x${nl}EOF" && allows "cat <<\\EOF${nl}a > b${nl}EOF"'
it "it blocks a redirect inside a command substitution in double quotes" 'blocks "echo \"\$(echo hi > a.txt)\""'
it "it blocks a write that follows a finished heredoc" 'allows "cat <<EOF${nl}x > y${nl}EOF" && blocks "cat <<EOF${nl}x${nl}EOF${nl}echo hi > z.txt"'

group "リダイレクトでファイルを書く形を止める"
it "it blocks echo > file" 'blocks "echo hi > a.txt"'
it "it blocks printf >> file" 'blocks "printf %s x >> log.txt"'
it "it blocks a redirect without a space before the file" 'blocks "echo hi >a.txt"'
it "it blocks a quoted target file" 'blocks "echo hi > \"my file.txt\""'
it "it blocks &> file" 'blocks "echo x &> out.log"'
it "it blocks 2> file" 'blocks "make 2> err.log"'
it "it blocks >| file" 'blocks "echo x >| a.txt"'
it "it blocks capturing command output to a file too, because any file write belongs to Write" 'blocks "npm test > result.txt"'
it "it blocks a redirect after a double-quoted string that holds an apostrophe" 'blocks "echo \"it'"'"'s\" > f.txt"'

group "tee・sed -i・perl -i を止める"
it "it blocks tee file" 'blocks "ls | tee out.txt"'
it "it blocks tee -a file" 'blocks "ls | tee -a out.txt"'
it "it blocks sed -i ''" 'blocks "sed -i '"''"' s/a/b/ f.txt"'
it "it blocks sed -i.bak" 'blocks "sed -i.bak s/a/b/ f.txt"'
it "it blocks sed --in-place" 'blocks "sed --in-place s/a/b/ f.txt"'
it "it blocks sed -E -i" 'blocks "sed -E -i s/a/b/ f.txt"'
it "it blocks sed with -i bundled after other options" 'blocks "sed -Ei s/a/b/ f.txt"'
it "it blocks tee at a command position after && or ;" 'blocks "cd x && tee out.txt" && blocks "true; tee out.txt"'
it "it blocks perl -pi -e" 'blocks "perl -pi -e s/a/b/ f.txt"'
it "it blocks perl -i -pe" 'blocks "perl -i -pe s/a/b/ f.txt"'

group "止めたときの伝え方"
blocks "echo hi > a.txt"
it "the block message names the Write and Edit tools" 'grep -q "Write" "$work/err" && grep -q "Edit" "$work/err"'
it "the block message names what was found" 'grep -q "a.txt" "$work/err"'

group "書き込まない形は通す"
it "it allows the commit message heredoc, even when the body holds > and <...>" \
  'allows "git commit -m \"\$(cat <<'"'"'EOF'"'"'${nl}feat: a > b${nl}${nl}Co-Authored-By: X <noreply@example.com>${nl}EOF${nl})\""'
it "it allows the commit message heredoc when the body holds an odd number of double quotes and >" \
  'allows "git commit -m \"\$(cat <<'"'"'EOF'"'"'${nl}say \"hi > there${nl}EOF${nl})\""'
it "it allows > as a comparison in arithmetic and [[ ]]" \
  'allows "echo \$((1>0))" && allows "(( x > 3 )) && echo y" && allows "[[ \$a > \$b ]] && echo y" && allows "echo \"\$((2>1))\""'
it "it still blocks a redirect after arithmetic" 'blocks "echo \$((1+1)) > n.txt"'
it "it allows perl -M with a module name that contains i" 'allows "perl -Mstrict -e 1" && allows "perl -MList::Util -e 1"'
it "it allows tee as an argument, not a command" 'allows "grep -r tee src" && allows "man tee" && allows "which tee"'
it "it allows a quoted /dev/null target" 'allows "ls > \"/dev/null\"" && allows "ls > '"'"'/dev/null'"'"'"'
it "it allows > inside a shell comment, but not a # inside a word" 'allows "ls # a > b" && blocks "echo a#b > f.txt"'
it "it allows > /dev/null 2>&1" 'allows "ls > /dev/null 2>&1"'
it "it allows >&2" 'allows "echo oops >&2"'
it "it allows 2>/dev/null" 'allows "ls x 2>/dev/null"'
it "it allows > inside single quotes" 'allows "jq '"'"'.a > 1'"'"' f.json"'
it "it allows > inside double quotes" 'allows "grep -E \"a>b\" f.txt"'
it "it allows an apostrophe inside double quotes" 'allows "echo \"it'"'"'s fine\""'
it "it allows a here-string" 'allows "wc -c <<< hello"'
it "it allows process substitution" 'allows "diff <(ls a) <(ls b)"'
it "it allows tee with no file and tee to /dev/stderr" 'allows "ls | tee | wc -l" && allows "ls | tee /dev/stderr | wc -l"'
it "it allows sed that prints to stdout" 'allows "sed -n 1,5p f.txt" && allows "sed -e s/a/b/ f.txt"'
it "it allows perl that prints to stdout" 'allows "perl -ne print f.txt"'
it "it allows a file name that merely contains -i" 'allows "sed -n 1p file-index.txt"'
it "it allows plain commands" 'allows "git log --oneline -5"'

group "やらないこと"
it "it does not try to catch interpreter writes such as python -c, because the hook guides and does not enforce" \
  'allows "python3 -c \"open(1)\""'
it "it does not block cp or mv, which copy files rather than author them" 'allows "cp a b" && allows "mv a b"'
it "it does not block in-place editors other than sed and perl, such as ruby -i" 'allows "ruby -i -pe x f.txt"'
it "it does not block commands that write through their own arguments, such as dd of=, touch, truncate, install, and ln" \
  'allows "dd if=a of=b" && allows "touch f.txt" && allows "truncate -s 0 f.txt" && allows "install -m 644 a b" && allows "ln -s a b"'
it "it does not block applying a patch file, because the patch itself was written with Write" \
  'allows "patch -p1 < fix.diff" && allows "git apply fix.diff"'
it "it does not look inside scripts that a command runs, such as make or npm run" 'allows "make build" && allows "npm run gen"'

group "入力が想定と違うとき"
code=$(printf '%s' '{ broken' | bash "$hook" >/dev/null 2>&1; echo $?)
it "it lets the call through on unreadable input, because a broken guide must not stop work" '[ "$code" = 0 ]'
code=$(jq -n '{tool_name:"Read",tool_input:{file_path:"a > b"}}' | bash "$hook" >/dev/null 2>&1; echo $?)
it "it lets a call without a command through" '[ "$code" = 0 ]'

finish
