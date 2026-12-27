#!/bin/sh
# Checks that the published site is the one in site/, file by file. Pages are cached
# for up to 10 minutes after a push, so an old page may just need a little longer.
set -eu
cd "$(dirname "$0")/../site"
url=${1:-https://rex-wip.silachev.com}
got=$(mktemp)
trap 'rm -f "$got"' EXIT
bad=0
for file in $(git ls-files); do
  path=$file
  [ "$file" = index.html ] && path=
  if ! curl -fsS "$url/$path" -o "$got"; then
    echo "missing: $file" >&2
    bad=1
    continue
  fi
  # Publishing adds ?v=COMMIT to the page's links (.github/workflows/pages.yml).
  if [ "$file" = index.html ]; then
    sed -E 's/\?v=[0-9a-f]{8}"/"/g' "$got" >"$got.page" && mv "$got.page" "$got"
  fi
  cmp -s "$file" "$got" || { echo "differs: $file" >&2; bad=1; }
done
[ "$bad" = 0 ] && echo "$url serves this version of site/."
exit "$bad"
