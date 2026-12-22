#!/usr/bin/env bash
# Push guard, called by .git/hooks/pre-push (tools/install_hooks.sh). The tests run on this machine; GitHub is the
# backup and runs nothing. tools/test.py leaves a git note (refs/notes/prepush) on a commit that passed all of them.
#   tools/prepush.sh                run the tests (python3 tools/test.py)
#   tools/prepush.sh --verify <sha> only check that the commits being pushed carry the note
cd "$(git rev-parse --show-toplevel)" || exit 1
[ "${1:-}" = "--verify" ] || exec python3 tools/test.py
shift
bad=0
for sha in "$@"; do
    if [ "$(git notes --ref=prepush show "$sha" 2>/dev/null)" != "ok" ]; then
        echo "prepush: $sha was not tested here - run python3 tools/test.py on it first"; bad=1
    fi
done
exit $bad
