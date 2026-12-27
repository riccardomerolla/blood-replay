#!/bin/sh
# Checks that each file here is refused, with the message on its `// want:` line.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
src="$here/../../src"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

check() {
    name=$(basename "$1" .blood)
    dir="$tmp/$name"
    mkdir -p "$dir/demo"
    cp "$src/tape.blood" "$src/derive.blood" "$src/internal.blood" "$dir/"
    cp "$1" "$dir/demo/"
    echo 'Package { name: "replay" }' > "$dir/package.blood"
    echo 'Workspace { members: [".", "demo"] }' > "$dir/workspace.blood"
    echo 'Package { name: "demo", deps: [Dep { name: "replay" }] }' > "$dir/demo/package.blood"
    want=$(sed -n '1s|^// want: ||p' "$1")
    if (cd "$dir" && blood check) > "$dir/log" 2>&1; then
        echo "FAIL $name: it was accepted"
    elif [ -n "$want" ] && grep -qF -- "$want" "$dir/log"; then
        echo "ok   $name"
    else
        echo "FAIL $name: wanted \"$want\", got:"
        cat "$dir/log"
    fi
}

for file in "$here"/*.blood; do
    check "$file" > "$tmp/$(basename "$file").result" &
done
wait
cat "$tmp"/*.result
! grep -q '^FAIL' "$tmp"/*.result
