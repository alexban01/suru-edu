#!/usr/bin/env bash
#
# pages-check.sh — may this repository's GitHub Pages site be published?
#
#   public repository                          -> yes
#   private or internal repository             -> only when its Pages site is
#                                                 itself private (visible only
#                                                 to people who can read the
#                                                 repository; GitHub offers this
#                                                 on Enterprise Cloud)
#   Pages not enabled                          -> no
#   visibility or Pages settings not readable  -> no, and exit 1
#
# A private repository never gets a public site by default: when GitHub does
# not say the site is private, it is treated as public.
#
# Usage: tools/harness/pages-check.sh [<owner/repo>]   (default: $GITHUB_REPOSITORY)
# Needs: gh, signed in, or GH_TOKEN with read access to the repository and to
#        its Pages settings (pages: read in a workflow).
# Output: "deploy=true" or "deploy=false" on stdout, also appended to
#         $GITHUB_OUTPUT when set; the reason on stderr. Exit 0 with an
#         answer, 1 when no answer could be read, 2 on a usage error.
#
# Test: bash tools/tests/test-harness-pages.sh

set -euo pipefail
IFS=$'\n\t'

repo="${1:-${GITHUB_REPOSITORY:-}}"
[[ "$repo" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] \
  || { printf 'pages-check: usage: pages-check.sh <owner/repo>\n' >&2; exit 2; }
command -v gh >/dev/null 2>&1 || { printf 'pages-check: gh is required; publishing nothing\n' >&2; exit 1; }

err="$(mktemp "${TMPDIR:-/tmp}/pages-check.XXXXXX")"
trap 'rm -f -- "$err"' EXIT

# decide <true|false> <reason>
decide() {
  printf 'pages-check: %s\n' "$2" >&2
  printf 'deploy=%s\n' "$1"
  if [[ -n "${GITHUB_OUTPUT:-}" ]]; then printf 'deploy=%s\n' "$1" >> "$GITHUB_OUTPUT"; fi
  exit 0
}

visibility="$(gh api "repos/${repo}" --jq .visibility 2>"$err")" || {
  printf 'pages-check: cannot read the visibility of %s; publishing nothing\n' "$repo" >&2
  cat -- "$err" >&2
  exit 1
}

if ! site_public="$(gh api "repos/${repo}/pages" --jq .public 2>"$err")"; then
  if grep -q 'HTTP 404' -- "$err"; then
    decide false "GitHub Pages is not enabled for ${repo} (Settings, Pages, Source: GitHub Actions). Nothing was published."
  fi
  printf 'pages-check: cannot read the Pages settings of %s; publishing nothing\n' "$repo" >&2
  cat -- "$err" >&2
  exit 1
fi

case "$visibility" in
  public)
    decide true "${repo} is public, so its Pages site may be too." ;;
  private | internal)
    [[ "$site_public" != "false" ]] || decide true "${repo} is ${visibility} and its Pages site is private."
    decide false "${repo} is ${visibility}, but its Pages site would be public. Make the site private (Settings, Pages, Visibility; GitHub Enterprise Cloud) or the repository public. Nothing was published." ;;
  *)
    printf 'pages-check: unknown visibility "%s" for %s; publishing nothing\n' "$visibility" "$repo" >&2
    exit 1 ;;
esac
