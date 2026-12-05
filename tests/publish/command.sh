#!/usr/bin/env bash
. "$(dirname "$0")/../lib.sh"
doc="$root/commands/publish.md"

readme_step() { awk '/^## 4\./{f=1;next} /^## /{f=0} f' "$doc"; }

group "README の手順"
it "the README step says to write the README in Japanese" 'readme_step | grep -q "in Japanese"'
it "the README step proofreads with docs-rules" 'readme_step | grep -q "docs-rules"'
it "the README step adds README.en.md only when overseas users are expected" 'readme_step | grep -q "overseas users.*README.en.md"'

finish
