#!/usr/bin/env bash

set -euo pipefail
shopt -s nullglob

tempfile=.temp-github-review.diff
trap "rm -f $tempfile" EXIT

usage() {
    cat <<EOF
This script verifies the deployed contracts on a chain ID for a given PR.

USAGE
    bash ./bin/github-review.sh <PR>

ARGUMENTS
    PR          The GitHub PR number

EXAMPLES
    bash ./bin/github-review.sh 123
EOF
}

if [[ -n "$(git status --porcelain)" ]]; then
    echo "ERROR: Dirty Git index, please commit all changes before continuing" 1>&2
    exit 1
fi
if ! command -v gh &> /dev/null; then
    echo "ERROR: Please install the 'gh' GitHub CLI" 1>&2
    exit 1
fi

if [[ "$#" -ne 1 ]]; then
    echo "ERROR: Invalid number of arguments" 1>&2
    usage
    exit 1
fi
if ! [[ $1 =~ ^[0-9]+$ ]]; then
    echo "ERROR: $1 is not a valid GitHub PR number" 1>&2
    exit 1
fi
pr=$1

# Validate PR exists and is open in this repository
if ! pr_state="$(gh pr view $pr --json state --jq '.state' 2>/dev/null)"; then
    echo "ERROR: PR #$pr does not exist in this repository" 1>&2
    exit 1
fi
if [[ "$pr_state" != "OPEN" ]]; then
    echo "ERROR: PR #$pr is not open (current state: $pr_state)" 1>&2
    exit 1
fi

chainid="$(gh pr view $pr | sed -nE 's/^- Chain_ID: ([0-9]+).*$/\1/p')"
if [[ -z $chainid ]]; then
    echo "ERROR: Chain ID not specified as per the PR Template" 1>&2
    exit 1
fi

# Optional alternative RPC URL. The deployment verification checks that it is one of the chain's
# RPCs on DefiLlama's ChainList, and uses the first one listed there if it is not specified.
rpc="$(gh pr view $pr | sed -nE 's/^- Chain_RPC: *([^[:space:]]+).*$/\1/p' | head -n 1)"

version="$(gh pr diff $pr --name-only | sed -nE 's|^src/assets/v([0-9\.]*)/.*$|\1|p' | sort -u)"
if [[ "$(echo "$version" | wc -w)" -ne 1 ]]; then
    echo "ERROR: Exactly one version must be added per PR" 1>&2
    exit 1
fi
versionFiles=(src/assets/v$version/*.json)
if [[ ${#versionFiles[@]} -eq 0 ]]; then
    echo "ERROR: Version $version doesn't exist" 1>&2
    exit 1
fi

# Fetching PR and checking if other files are changed or not.
echo "Checking changes to other files"
if [[ -n "$(gh pr diff $pr --name-only | grep -v -e 'src/assets/v'$version'/.*\.json')" ]]; then
    echo "ERROR: PR contains changes in files other than src/assets/v$version/*.json" 1>&2
    echo "Changed files:"
    echo "$(gh pr diff $pr --name-only | grep -v -e 'src/assets/v'$version'/.*\.json')" 1>&2
    exit 1
fi

echo "Checking changes to assets files"
gh pr diff $pr > .temp-github-review.diff # This line fetches the diff output of the PR
pnpm run review:diff --diffPatchFileName .temp-github-review.diff --verbose

# Assume that if `GITHUB_HEAD_REF` is set, then we are running in CI and have already checked out
# the deployment files, otherwise apply the patch on top of the current branch.
if [[ -z "$GITHUB_HEAD_REF" ]]; then
    gh pr diff $pr --patch | git apply --include 'src/assets/v'$version'/**' --verbose
fi

echo "Verifying Deployment Asset"
pnpm run review:verify-deployment --version "v$version" --chainId "$chainid" ${rpc:+--rpc "$rpc"} --verbose
echo "Network addresses & Code hashes are correct"

git restore --ignore-unmerged -- src/assets

# NOTE/TODO
# - We should still manually verify there is no removal of deployment types for a single chain.
