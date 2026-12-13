#!/usr/bin/env bash
#
# guard.sh — one pre-tool-use guard for every agent tool that supports hooks.
# It reads the tool's hook payload on stdin, recognises whose it is, and
# answers in that tool's own format.
#
# What it refuses or questions:
#   shell command   a direct `git push` to a protected branch        -> deny
#                   naming a secret file, directly or by a glob that
#                   matches one (read, print, copy, source, redirect):
#                   `cat .env`, `. .env.local`, `< id_rsa`            -> deny
#                   grep -r over a tree holding an environment file
#                   that --include/--exclude do not leave out         -> deny
#                   a glob too broad to check (wildcards in more than
#                   two path components, more than 300 matches)       -> ask
#                   rm, rmdir, unlink, find -delete, git clean aimed
#                   outside the project, at the project root, at / or
#                   at the home directory                             -> deny
#                   a live-looking key or token in the command        -> deny
#   file read       secret material, key files, state files           -> deny
#                   (generated adapters and .git/ may be read)
#   file write      secret material, key files, state files, .git/,
#                   also each file a Copilot patch names              -> deny
#                   a live-looking key or token in the new content    -> deny
#                   invisible or bidirectional-control characters    -> deny
#                   a literal concealment directive                   -> deny
#                   a generated per-tool adapter (edit its source)    -> deny
#                   text that resembles concealment or an embedded
#                   instruction for a later agent                     -> ask
# Rules: docs/process/git-workflow.md, docs/process/output-integrity.md.
#
# Shell commands are split into words the way the shell would (quotes,
# escapes, $( ) and backticks as commands of their own, redirections, heredoc
# bodies skipped; ~, set variables, braces and globs expanded) by the perl
# program below; nothing is run. A metadata-only command (ls, stat, test,
# echo, printf, git check-ignore, ...), an assignment, free text (a word with a
# space: a commit message, a PR body) and the value of an option that uses a
# key without printing it (ssh -i, curl --cacert/--cert/--key) may name a
# secret file; a redirection to or from one never may. A deletion target is
# judged as written and as the kernel resolves it (symlinks followed, ".."
# after a symlink taken physically). One whose value is only known when the
# command runs ($(...), a variable set earlier in the same command, xargs
# input) is not judged: the check catches literal mistakes, not every
# possible one. Key values are never echoed back, only line numbers.
#
# Payloads recognised (stdin JSON):
#   Claude Code      {tool_name, tool_input:{command | file_path, content | new_string}}
#   GitHub Copilot   {toolName, toolArgs}  (toolArgs an object or a JSON string)
#   Antigravity      {toolCall:{name, args:{CommandLine | Path, Content | Replacement}}}
# Answers:
#   Claude Code      deny: reason on stderr, exit 2; ask: hookSpecificOutput JSON
#   GitHub Copilot   {"permissionDecision": ...} on stdout; deny also exits 2
#   Antigravity      {"decision": ...} on stdout, exit 0
#
# Only new content is scanned (never the text being replaced), so removing a
# pattern is never blocked. A payload that cannot be parsed, or a missing jq or
# perl, DENIES: a guard that cannot run must not pass a write.
#
# Overrides, each on its own line of the content with a reason, visible in the
# diff:  HARNESS-GUARDRAIL-ALLOW: <reason>           concealment / instruction tiers
#        HARNESS-GUARDRAIL-ALLOW-UNICODE: <reason>   the unicode tier
# Protected branches: HARNESS_PROTECTED_BRANCHES, default "main|master|develop|staging".
#
# Test: bash tools/tests/test-harness-guard.sh

set -euo pipefail
IFS=$'\n\t'

tool="unknown"

# answer <deny|ask|allow> <reason>
answer() {
  local decision="$1" reason="${2:-}"
  case "${tool}:${decision}" in
    antigravity:allow) printf '{"decision":"allow"}\n' ;;
    antigravity:*) jq -cn --arg d "$decision" --arg r "$reason" '{decision:$d, reason:$r}' ;;
    copilot:allow) : ;;
    copilot:ask) jq -cn --arg r "$reason" '{permissionDecision:"ask", permissionDecisionReason:$r}' ;;
    copilot:deny)
      jq -cn --arg r "$reason" '{permissionDecision:"deny", permissionDecisionReason:$r}'
      printf '%s\n' "$reason" >&2
      exit 2
      ;;
    *:allow) : ;;
    *:ask)
      jq -cn --arg r "$reason" \
        '{hookSpecificOutput:{hookEventName:"PreToolUse", permissionDecision:"ask", permissionDecisionReason:$r}}'
      ;;
    *:deny)
      printf '%s\n' "$reason" >&2
      exit 2
      ;;
  esac
  exit 0
}

# Without jq no tool-specific answer can be built: exit 2 is a refusal in the
# tools that read exit codes.
command -v jq >/dev/null 2>&1 || { printf 'guard: jq is required; refusing.\n' >&2; exit 2; }

input="$(cat)"

# One jq pass: tool, kind, and the three strings, base64-free and NUL-safe by
# emitting a JSON array that is then read field by field.
parsed="$(jq -c '
  def obj: if type == "string" then (try fromjson catch {}) else (. // {}) end
           | if type == "object" then . else {} end;
  def str: if type == "string" then . else "" end;
  if (.toolCall | type) == "object" then
    (.toolCall.args | obj) as $a
    | {tool: "antigravity", name: (.toolCall.name | str), cwd: "",
       command: ($a.CommandLine | str), path: ($a.Path | str),
       content: (($a.Content | str) + ($a.Replacement | str))}
  elif has("toolName") then
    # A patch carries the lines it removes as well: only its added lines are
    # new. It names its files inside: each is held to the path rules.
    def ispatch: test("^\\*\\*\\* Begin Patch") or test("(^|\\n)--- [^\\n]*\\n\\+\\+\\+ ");
    def added: if ispatch
               then split("\n") | map(select(startswith("+") and (startswith("+++") | not)) | .[1:]) | join("\n")
               else . end;
    def files: if ispatch
               then [split("\n")[] | (capture("^\\*\\*\\* (Add|Update|Delete) File: (?<p>.+)$"), capture("^\\+\\+\\+ (b/)?(?<p>.+)$"), capture("^\\*\\*\\* Move to: (?<p>.+)$")) | .p | select(. != "/dev/null")]
               else [] end;
    (.toolArgs | obj) as $a
    | {tool: "copilot", name: (.toolName | str), cwd: (.cwd | str),
       command: ($a.command | str),
       path: (($a.path // $a.file_path // $a.filePath) | str),
       ppaths: ((($a.patch | str | files) + ($a.input | str | files)) | join("\n")),
       content: ([$a.content, $a.file_text, $a.new_str, $a.new_string, ($a.patch | str | added), ($a.input | str | added)]
                 | map(str) | map(select(. != "")) | join("\n"))}
  else
    (.tool_input | obj) as $a
    | {tool: "claude", name: (.tool_name | str), cwd: (.cwd | str),
       command: (($a.command // .command) | str),
       path: (($a.file_path // $a.notebook_path // $a.path) | str),
       content: ([$a.content, $a.new_string, $a.new_source] | map(str) | join(""))}
  end' <<< "$input" 2>/dev/null)" || parsed=""

if [[ -z "$parsed" ]]; then
  printf 'guard: could not parse the hook payload; refusing.\n' >&2
  printf '{"decision":"deny","reason":"guard: could not parse the hook payload","permissionDecision":"deny","permissionDecisionReason":"guard: could not parse the hook payload"}\n'
  exit 2
fi

tool="$(jq -r '.tool' <<< "$parsed")"
name="$(jq -r '.name' <<< "$parsed")"
hook_cwd="$(jq -r '.cwd' <<< "$parsed")"
command="$(jq -r '.command' <<< "$parsed")"
path="$(jq -r '.path' <<< "$parsed")"
content="$(jq -r '.content' <<< "$parsed")"
ppaths="$(jq -r '.ppaths // ""' <<< "$parsed")"

# A tool known to only read. Any other tool, known or not, is held to the
# write rules, which are the stricter ones.
case "$name" in
  Read | Grep | view | read_file | view_file | grep_search) access="read" ;;
  *) access="write" ;;
esac

tmp="$(mktemp "${TMPDIR:-/tmp}/harness-guard.XXXXXX")" || answer deny "guard: mktemp failed; refusing."
trap 'rm -f -- "$tmp"' EXIT

# secret_reason <path>: sets SR to why reading or changing this path would
# expose or alter a secret, or to "" when it would not (a variable, not output:
# it runs once per shell word, and a subshell each time is slow). One list for
# file tools and shell words.
secret_reason() {
  local p="$1" b="${1##*/}"
  SR=""
  case "$p" in
    *.pem | *.key | *.p12 | *.pfx | *.jks | *.keystore) SR="private key or certificate material"; return ;;
    *.tfstate | *.tfstate.backup | *.tfplan) SR="infrastructure state or plan"; return ;;
    */secrets/* | secrets/*) SR="path inside a secrets/ directory"; return ;;
    */tier1-perimeter/backups/* | tier1-perimeter/backups/*) SR="firewall configuration backup (password hashes, keys)"; return ;;
    */.ssh/*.pub | .ssh/*.pub) return ;;
    */.ssh/* | .ssh/* | */.aws/* | .aws/* | */.gnupg/* | .gnupg/*) SR="credential directory"; return ;;
  esac
  case "$b" in
    .env.example | .env.sample | .env.template | .env.*.example | .env.*.sample | .env.*.template) : ;;
    .env | .env.*) SR="environment file, likely holding secrets" ;;
    id_rsa | id_dsa | id_ecdsa | id_ed25519 | credentials.json | service-account*.json | .netrc | .npmrc | .pypirc) SR="credential file" ;;
  esac
}

SECRET_HINT="Its contents would land in the transcript, or it would change outside review. To learn whether a key is set without seeing its value: tools/harness/env-check.sh KEY [KEY...]. Otherwise ask the person to run the command themselves."

# key_lines <file>: the line numbers (up to five, comma-separated) holding a
# live-looking key or token. Prints nothing and returns 0 when there is none.
# Known key shapes count unless the value holds a placeholder word. A generic
# credential (api_key = ..., password: ..., Bearer ..., -u user:...) counts
# only when its value holds a run of 20+ letters and digits mixing both, does
# not start like a path (/, ./, ~), is not an upper-case name, does not read
# the environment or a secret store, and holds no placeholder word.
key_lines() {
  perl -ne '
    BEGIN {
      $fake = qr/example|sample|placeholder|dummy|fake|redacted|changeme|change_me|your[-_]|xxxx|\.\.\.|<[a-z_]/i;
      $env  = qr/^(process\.env|import\.meta\.env|os\.environ|os\.getenv|getenv|ENV|System\.getenv|secrets\.|vars\.)/;
      sub random { my $v = shift;
        return 0 if $v =~ m{^(/|\./|~)} || $v =~ $fake || $v =~ $env;
        return 0 if $v =~ /^[A-Z0-9_]+$/;
        while ($v =~ /([A-Za-z0-9]{20,})/g) { my $r = $1; return 1 if $r =~ /[0-9]/ && $r =~ /[A-Za-z]/ }
        0 }
    }
    my $hit = 0;
    while (/(-----BEGIN [A-Z ]*PRIVATE KEY(?: BLOCK)?-----|\b(?:AKIA|ASIA)[0-9A-Z]{16}\b|\bgh[pousr]_[A-Za-z0-9]{36,}|\bgithub_pat_[A-Za-z0-9_]{22,}|\bglpat-[A-Za-z0-9_-]{20,}|\bxox[baprs]-[A-Za-z0-9-]{10,}|\bsk-ant-[A-Za-z0-9_-]{20,}|\bsk-proj-[A-Za-z0-9_-]{20,}|\bsk-[A-Za-z0-9]{32,}|\bAIza[0-9A-Za-z_-]{35}|\b[rs]k_(?:live|test)_[0-9A-Za-z]{24,}|\bhf_[A-Za-z0-9]{34,}|\bnpm_[A-Za-z0-9]{36}\b|\bSG\.[A-Za-z0-9_-]{22}\.[A-Za-z0-9_-]{43})/g) {
      $hit = 1 unless $1 =~ $fake;
    }
    if (!$hit) {
      while (/(?i:api[_-]?key|secret|token|passw(?:or)?d|credential)[A-Za-z_]*["\x27]?\s*[:=]\s*["\x27]?([A-Za-z0-9_\/+=.-]{20,})/g) { my $v = $1; $hit = 1 if random($v) }
      while (/\bBearer\s+([A-Za-z0-9_\/+=.-]{20,})/g) { my $v = $1; $hit = 1 if random($v) }
      while (/(?:^|\s)(?:-u|--user)\s+["\x27]?[^\s:"\x27]+:([^\s"\x27@]{20,})/g) { my $v = $1; $hit = 1 if random($v) }
    }
    push @l, $. if $hit;
    END { print join(",", @l[0 .. ($#l < 4 ? $#l : 4)]) if @l }
  ' -- "$1"
}

KEY_HINT="Do not repeat the value. Read it from the environment where it is used, keep the real value in the local environment file, and list only the key name in the example file. If it is a placeholder or a test fixture, make it obviously fake (a word such as example or placeholder in the value) or assemble it at run time."

# The shell-command scanner. Input: the command on stdin. Environment:
# GUARD_CWD (where the command starts), GUARD_ROOT (the project), GUARD_ROOT2
# (the repository holding GUARD_CWD, when that differs: a worktree), HOME,
# TMPDIR. Output, one record per line, tab-separated:
#   A <safe 0|1> <word>   a word of a simple command, and each file a glob word
#                         matches; safe=1 when the word may name a secret file
#                         (a metadata-only command, an assignment, the value of
#                         an option that uses a key without printing it)
#   R <word>              the target of a redirection, and its glob matches
#   G <file>              an environment file a recursive grep would read
#   D <reason>            a deletion target that must be refused
# shellcheck disable=SC2016  # perl source: $ is perl's, not the shell's
SHELL_SCAN='
use strict; use warnings; use Cwd qw(realpath); use File::Glob ();
local $/; my $s = <STDIN>; $s = "" unless defined $s;
my (@segs, @args, @redirs, @stack, @heredocs);
my ($cur, $has, $q, $redir, $depth) = ("", 0, "", 0, 0);
sub ptok { if ($has) { if ($redir) { push @redirs, $cur } else { push @args, $cur } $redir = 0 } $cur = ""; $has = 0 }
sub pseg { ptok(); $redir = 0; push @segs, [[@args], [@redirs], $depth] if @args || @redirs; @args = (); @redirs = () }
# A substitution ( $( ) or backticks ) is a command of its own, run in a
# subshell. The command and word around it wait on the stack; when it closes,
# the word goes on with "$(" in it, so expand() calls it unknown and
# "$(pwd)/.env" still ends in .env.
sub sopen { push @stack, [shift, $q, [@args], [@redirs], $cur . "\$(", $redir];
  @args = (); @redirs = (); $cur = ""; $has = 0; $redir = 0; $q = ""; $depth++ }
sub sclose { pseg(); my $f = pop @stack; @args = @{ $f->[2] }; @redirs = @{ $f->[3] };
  ($cur, $has, $redir, $q) = ($f->[4], 1, $f->[5], $f->[1]); $depth-- }
my $n = length $s;
for (my $i = 0; $i < $n; $i++) {
  my $c = substr($s, $i, 1); my $nx = $i + 1 < $n ? substr($s, $i + 1, 1) : "";
  if ($q eq "\x27") { if ($c eq "\x27") { $q = "" } else { $cur .= ($c eq "\$" ? "\0" : $c) } next }
  if ($q eq "a") {   # $'...': a backslash escapes the next character
    if ($c eq "\\" && $nx ne "") { $cur .= $nx; $i++ } elsif ($c eq "\x27") { $q = "" } else { $cur .= ($c eq "\$" ? "\0" : $c) }
    next;
  }
  if ($q eq "\"") {
    if ($c eq "\"") { $q = ""; next }
    if ($c eq "\\" && $nx ne "") { $cur .= $nx; $i++; next }
    if ($c eq "\$" && $nx eq "(") { sopen("("); $i++; next }
    if ($c eq "`") { if (@stack && $stack[-1][0] eq "`") { sclose() } else { sopen("`") } next }
    $cur .= $c; next;
  }
  if ($c eq "\$" && $nx eq "\x27") { $q = "a"; $has = 1; $i++; next }
  if ($c eq "\x27" || $c eq "\"") { $q = $c; $has = 1; next }
  if ($c eq "\\") { if ($nx eq "\n") { $i++ } elsif ($nx ne "") { $cur .= $nx; $has = 1; $i++ } next }
  if ($c eq "\$" && $nx eq "(") { sopen("("); $i++; next }
  if ($c eq "`") { if (@stack && $stack[-1][0] eq "`") { sclose() } else { sopen("`") } next }
  if ($c eq ")") { if (@stack && $stack[-1][0] eq "(") { sclose() } else { pseg() } next }
  if ($c eq "#" && !$has) { my $e = index($s, "\n", $i); $i = ($e < 0 ? $n : $e) - 1; next }
  if ($c eq " " || $c eq "\t") { ptok(); next }
  if ($c eq "\n") {
    pseg();
    while (@heredocs) {
      my ($d, $strip) = @{ shift @heredocs };
      while ($i + 1 < $n) {
        my $e = index($s, "\n", $i + 1); $e = $n if $e < 0;
        my $line = substr($s, $i + 1, $e - $i - 1); $i = $e;
        $line =~ s/^\t+// if $strip;
        last if $line eq $d;
      }
    }
    next;
  }
  if (substr($s, $i, 3) eq "<<<") { ptok(); $i += 2; next }
  if ($c eq "<" && $nx eq "<") {
    ptok();
    if (substr($s, $i + 2) =~ /^(-?)[ \t]*(?:\x27([^\x27]*)\x27|"([^"]*)"|\\?([A-Za-z0-9_.-]+))/) {
      push @heredocs, [defined $2 ? $2 : defined $3 ? $3 : $4, $1 eq "-"];
      $i += 1 + length($&);
    } else { $i++ }
    next;
  }
  if ($c eq "<" || $c eq ">" || ($c eq "&" && $nx eq ">")) {
    if ($has && $cur =~ /^[0-9]+$/) { $cur = ""; $has = 0 }
    ptok(); $redir = 1;
    $i++ if $c eq "&";
    $i++ while $i + 1 < $n && substr($s, $i + 1, 1) =~ /[>&|]/;
    next;
  }
  if ($c eq ";" || $c eq "&" || $c eq "|" || $c eq "(") { pseg(); next }
  $cur .= $c; $has = 1;
}
pseg();

my $home = defined $ENV{HOME} ? $ENV{HOME} : "";
my %local;
sub norm { my @o; for my $x (split m{/+}, shift) { next if $x eq "" || $x eq "."; if ($x eq "..") { pop @o } else { push @o, $x } } "/" . join("/", @o) }
sub expand {
  my $w = shift; my $unk = 0;
  $w =~ s{^~(?=/|$)}{$home};
  $w =~ s{\$\{([A-Za-z_][A-Za-z0-9_]*)\}|\$([A-Za-z_][A-Za-z0-9_]*)}{ my $v = defined $1 ? $1 : $2; $unk = 1 if $local{$v}; defined $ENV{$v} ? $ENV{$v} : "" }ge;
  return undef if $unk || $w =~ /\$/;
  $w =~ s/\0/\$/g; $w;
}
# resolve: the absolute path as written, not yet normalised (a symlink before
# a ".." must be seen by phys), or undef when it is only known at run time.
sub resolve { my ($w, $base) = @_; my $x = expand($w); return undef unless defined $x && $x ne "";
  return $x if $x =~ m{^/}; return undef unless defined $base; "$base/$x" }
sub under { my ($p, $r) = @_; $r =~ s{/+$}{}; $r eq "" || $p eq $r || index($p, "$r/") == 0 }
# phys: where the kernel lands. Every component but the last is followed when
# it is a symlink; the last only when $follow (a trailing "/", find -L).
sub phys { my ($p, $follow) = @_; my @c = grep { $_ ne "" && $_ ne "." } split m{/+}, $p; my $cur = "";
  for my $k (0 .. $#c) {
    if ($c[$k] eq "..") { $cur =~ s{/[^/]*$}{}; next }
    my $next = "$cur/$c[$k]";
    if (($k < $#c || $follow) && -e $next) { my $r = realpath($next); $cur = defined $r ? ($r eq "/" ? "" : $r) : $next }
    else { $cur = $next }
  }
  $cur eq "" ? "/" : $cur }
sub forms { my ($p, $follow) = @_; (norm($p), phys($p, $follow || $p =~ m{/$})) }
my @roots = map { (norm($_), realpath($_) || ()) } grep { defined && $_ ne "" } ($ENV{GUARD_ROOT}, $ENV{GUARD_ROOT2});
my @temps = ("/tmp", "/private/tmp", "/var/folders", "/private/var/folders");
push @temps, norm($ENV{TMPDIR}), (realpath($ENV{TMPDIR}) || ()) if $ENV{TMPDIR};
sub verdict {
  my ($p, $whole, $follow) = @_; my @f = forms($p, $follow);
  for my $x (@f) { return "is the filesystem root or the home directory" if $x eq "/" || ($home ne "" && $x eq norm($home)) }
  for my $x (@f) { for my $r (@roots) { (my $rr = $r) =~ s{/+$}{}; return "is the project root itself" if $whole && $x eq $rr } }
  # Every form must be inside: the path as written and the one a symlink leads to.
  FORM: for my $x (@f) {
    for my $r (@roots) { next FORM if under($x, $r) }
    for my $t (@temps) { (my $tt = $t) =~ s{/+$}{}; next FORM if index($x, "$tt/") == 0 }
    return @roots ? "is outside the project ($roots[0])" : "is outside any project the guard could identify";
  }
  "";
}
sub gitsub { my ($a, $d) = @_; my @a = @$a;
  while (@a && $a[0] =~ /^-/) { my $o = shift @a;
    if ($o eq "-C" && @a) { my $x = resolve(shift(@a), $d); $d = defined $x ? phys($x, 1) : undef }
    elsif ($o =~ /^(-c|--git-dir|--work-tree|--namespace)$/) { shift @a } }
  (@a ? $a[0] : "", $d) }
sub clean { my $x = shift; $x =~ s/\0/\$/g; $x =~ s/[\t\n]/ /g; $x }

my %prefix = map { $_ => 1 } qw(sudo doas command builtin exec nice nohup time env xargs then do else elif if while until ! { });
# Commands that only look at a name or print their arguments; ssh-add loads a
# key into the agent without printing it.
my %safe = map { $_ => 1 } qw(ls stat test [ [[ echo printf file true : type which ssh-add);
# Options whose value a program uses without printing it.
my $use = qr/^--(cacert|capath|cert|key|identity-file)$/;
our $d = $ENV{GUARD_CWD};
# Globs are judged by what they match. One that cannot be judged cheaply
# (wildcards in more than two path components, or more than 300 matches)
# comes back as undef, and the caller asks the person.
my $GLOB_MAX = 300;
sub braces { my $w = shift;
  return ($w) unless $w =~ /^(.*?)\{([^{}]*,[^{}]*)\}(.*)$/s;
  my ($pre, $mid, $post) = ($1, $2, $3); my @o = map { braces("$pre$_$post") } split /,/, $mid, -1;
  splice(@o, 50) if @o > 50; @o }
sub matches { my $w = shift; return () unless $w =~ /[*?\[]/;
  my $x = expand($w); return () unless defined $x;
  return undef if (grep { /[*?\[]/ } split m{/}, $x) > 2;
  my $abs = $x =~ m{^/}; return () unless $abs || defined $d;
  my @m = grep { -e || -l } File::Glob::bsd_glob($abs ? $x : "$d/$x");
  return undef if @m > $GLOB_MAX;
  $abs ? @m : map { substr($_, length($d) + 1) } grep { index($_, "$d/") == 0 } @m }
# globbed <word>: what is judged for a word: each brace alternative, by its
# glob matches when it has any, else as written; undef when unjudgeable.
sub globbed { my @o;
  for my $b (braces($_[0])) { my @m = matches($b); return undef if @m == 1 && !defined $m[0]; push @o, @m ? @m : ($b) }
  @o }
sub emit { my ($tag, $w) = @_; my @g = globbed($w);
  if (@g == 1 && !defined $g[0]) { print "X\t", clean($w), "\n"; return }
  print "$tag\t", clean($_), "\n" for @g }
# fnm: a grep --include/--exclude pattern against a file name.
sub fnm { my ($p, $f) = @_; my $r = quotemeta($p); $r =~ s/\\\*/.*/g; $r =~ s/\\\?/./g; $f =~ /^$r$/ }
for my $seg (@segs) {
  my @a = @{ $seg->[0] };
  emit("R", $_) for @{ $seg->[1] };
  while (@a && ($prefix{$a[0]} || $a[0] =~ /^[A-Za-z_][A-Za-z0-9_]*=/)) {
    my $w = shift @a;
    # An assignment only names a path; reading it would be another command.
    if ($w =~ /^([A-Za-z_][A-Za-z0-9_]*)=/) { $local{$1} = 1; print "A\t1\t", clean($w), "\n" }
  }
  next unless @a;
  (my $cmd = $a[0]) =~ s{.*/}{};
  my @rest = @a[1 .. $#a];
  my ($sub, $gd) = $cmd eq "git" ? gitsub(\@rest, $d) : ("", undef);
  my $safe = $safe{$cmd} || ($cmd eq "git" && $sub =~ /^(check-ignore|ls-files|status)$/) ? 1 : 0;
  for my $k (0 .. $#a) {
    my $w = $a[$k]; my $p = $k ? $a[$k - 1] : "";
    my $s = $safe || $p =~ $use || $w =~ /^--(cacert|capath|cert|key|identity-file)=/
      || ($p eq "-i" && $cmd =~ /^(ssh|scp|sftp)$/) ? 1 : 0;
    if ($s) { print "A\t1\t", clean($w), "\n" } else { emit("A\t0", $w) }
  }
  if ($cmd =~ /^(export|local|declare|typeset|readonly|read|for)$/) { for (@rest) { $local{$1} = 1 if /^([A-Za-z_][A-Za-z0-9_]*)/ } next }
  if ($cmd eq "cd" || $cmd eq "pushd") {
    next if $seg->[2];   # inside $( ): a subshell, the outer directory stays
    my @w = grep { !/^-[LPe@]+$/ } @rest;
    my $physical = grep { /^-[LPe@]*P/ } @rest;
    my $x = !@w ? ($home ne "" ? $home : undef) : $w[0] eq "-" ? undef : resolve($w[0], $d);
    $d = !defined $x ? undef : $physical ? phys($x, 1) : norm($x);
    next;
  }
  # grep -r reads every file below its start, an environment file included,
  # unless --include leaves it out or --exclude keeps it out. The walk is
  # bounded; past the bound the person is asked.
  if ($cmd =~ /^[ef]?grep$/ && grep({ /^-[A-Za-z]*[rR]/ || /^--(dereference-)?recursive$/ } @rest) && defined $d) {
    my (@inc, @exc);
    for my $k (0 .. $#rest) {
      push @inc, $1 if $rest[$k] =~ /^--include=(.*)$/; push @exc, $1 if $rest[$k] =~ /^--exclude=(.*)$/;
      push @inc, $rest[$k + 1] if $rest[$k] eq "--include" && $k < $#rest; push @exc, $rest[$k + 1] if $rest[$k] eq "--exclude" && $k < $#rest;
    }
    my @dirs = grep { defined && -d } map { my $x = /^-/ ? undef : resolve($_, $d); defined $x ? norm($x) : undef } @rest;
    @dirs = ($d) unless @dirs;
    my $budget = 20000;
    for my $dir (@dirs) {
      require File::Find; File::Find::find({ no_chdir => 1, wanted => sub {
        if (--$budget < 0) { $File::Find::prune = 1; return }
        (my $b = $File::Find::name) =~ s{.*/}{};
        if (-d $File::Find::name) { $File::Find::prune = 1 if $b eq ".git"; return }
        return unless $b =~ /^\.env/;
        return if @inc && !grep { fnm($_, $b) } @inc;
        return if grep { fnm($_, $b) } @exc;
        print "G\t", clean($File::Find::name), "\n";
      } }, $dir);
    }
    print "X\tgrep -r over more than 20000 entries\n" if $budget < 0;
  }
  my @t;
  if ($cmd =~ /^(rm|rmdir|unlink|trash|shred)$/) {
    my $end = 0;
    for (@rest) { if (!$end && $_ eq "--") { $end = 1; next } next if !$end && /^-./; push @t, [$cmd, $_, resolve($_, $d), 0] }
  } elsif ($cmd eq "find") {
    my $del = grep { $_ eq "-delete" } @rest;
    for my $k (0 .. $#rest - 1) { if ($rest[$k] =~ /^-(exec|execdir|ok|okdir)$/) { (my $e = $rest[$k + 1]) =~ s{.*/}{}; $del = 1 if $e =~ /^(rm|rmdir|unlink|shred)$/ } }
    my @r = @rest; my $follow = 0;
    while (@r && $r[0] =~ /^-([HLP]|D|O[0-9]*)$/) { my $o = shift @r; $follow = 1 if $o =~ /^-[HL]$/; shift @r if $o eq "-D" }
    if ($del) { my @sp; for (@r) { last if /^[-!(]/; push @sp, $_ } @sp = (".") unless @sp; push @t, ["find", $_, resolve($_, $d), $follow] for @sp }
  } elsif ($cmd eq "git" && $sub eq "clean") {
    push @t, ["git clean", defined $gd ? $gd : ".", $gd, 1];
  }
  for (@t) {
    my ($c, $raw, $res, $follow) = @$_;
    next unless defined $res;
    my $why = verdict($res, $c !~ /^(find|git clean)$/, $follow);
    print "D\t$c target \"", clean($raw), "\" resolves to ", norm($res), ", which $why.\n" if $why ne "";
  }
}
'

# --- shell commands: perl is needed to read them ---------------------------------
if [[ -n "$command" ]]; then
  command -v perl >/dev/null 2>&1 || answer deny "guard: perl is required to check shell commands; refusing."
fi

# --- shell: no direct push to a protected branch ----------------------------
# [[:space:]], not \s: BSD grep reads \s as a literal s. [^|&;]* keeps a match
# inside one command of a chain. The branch must be a whole refspec token, so
# feature/main-menu and a tag such as main-1 pass. Here-strings, not
# `printf | grep -q`: under pipefail grep leaving at its first match kills a
# producer still writing, and the pipeline would read as "no match".
if [[ -n "$command" ]]; then
  protected="(${HARNESS_PROTECTED_BRANCHES:-main|master|develop|staging})"
  git_push='git([[:space:]]+(-[Cc][[:space:]]+[^[:space:]|&;]+|--[[:alnum:]-]+(=[^[:space:]|&;]+)?))*[[:space:]]+push'
  end="([[:space:]]|\$|[;&|)\"'])"
  ref="[[:space:]:\"'][+]?(refs/heads/)?${protected}${end}"
  pat_remote="${git_push}([[:space:]][^|&;]*)?[[:space:]=](origin|upstream)([[:space:]][^|&;]*)?${ref}"
  pat_head="${git_push}([[:space:]][^|&;]*)?[[:space:]]HEAD:(refs/heads/)?${protected}${end}"
  if grep -qE "$pat_remote" <<< "$command" || grep -qE "$pat_head" <<< "$command"; then
    answer deny "Blocked: a direct push to a protected branch. Push a feature/<name> or fix/<name> branch and open a PR (docs/process/git-workflow.md)."
  fi
fi

# --- shell: secret files, deletions outside the project, key literals ---------
if [[ -n "$command" ]]; then
  # The roots matter only to a deletion; finding them costs two git calls.
  cwd="$PWD"
  [[ -n "$hook_cwd" && -d "$hook_cwd" ]] && cwd="$hook_cwd"
  root="" root2=""
  if [[ "$command" =~ (rm|rmdir|unlink|trash|shred|find|clean) ]]; then
    root2="$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null || true)"
    root="${CLAUDE_PROJECT_DIR:-${root2:-$cwd}}"
    # A hook started in the home directory, or at /, has not found a project:
    # with no project, only temporary directories are deletable.
    [[ "$root" != "${HOME:-/}" && "$root" != "/" ]] || root=""
    [[ "$root2" != "${HOME:-/}" && "$root2" != "/" ]] || root2=""
  fi
  unjudged=""
  printf '%s' "$command" > "$tmp"
  scan="$(GUARD_CWD="$cwd" GUARD_ROOT="$root" GUARD_ROOT2="$root2" perl -e "$SHELL_SCAN" < "$tmp" 2>/dev/null)" \
    || answer deny "guard: the shell-command scan failed; refusing."
  while IFS=$'\t' read -r kind f1 f2; do
    case "$kind" in
      D) answer deny "Blocked: ${f1} Deleting outside the project is not part of a task here: delete inside the repository or under a temporary directory, or ask the person to run it." ;;
      G) secret_reason "$f1"; [[ -z "$SR" ]] || answer deny "Blocked: a recursive grep here would read ${f1}. Add --exclude='.env*', or use git grep, which searches tracked files only. ${SECRET_HINT}"
         continue ;;
      X) unjudged="${unjudged:-$f1}"; continue ;;
      R) word="$f1" ;;
      A) [[ "$f1" == 1 ]] && continue; word="$f2" ;;
      *) continue ;;
    esac
    # A word with a space is free text (a message, a title, a body), not a
    # path, unless its last path component has no space ("my dir/.env").
    # An --include or --exclude option names a file to select or keep out.
    if [[ "$word" == *[[:space:]]* ]]; then
      [[ "$word" == */* && "${word##*/}" != *[[:space:]]* ]] || continue
    fi
    [[ "$word" != --exclude* && "$word" != --include* ]] || continue
    secret_reason "$word"
    [[ -n "$SR" || "$word" != *=* ]] || secret_reason "${word##*=}"
    reason="$SR"
    [[ -z "$reason" ]] || answer deny "Blocked: the command names ${word} (${reason}). ${SECRET_HINT}"
  done <<< "$scan"
  lines="$(key_lines "$tmp")" || answer deny "guard: the key scan failed; refusing."
  [[ -z "$lines" ]] || answer deny "Blocked: the command holds what looks like a live key or token (line ${lines}). A key in a command lands in logs and shell history. ${KEY_HINT}"
  # Nothing was refused, but one word was too broad to check for secret files.
  [[ -z "${unjudged:-}" ]] || answer ask "The guard could not check ${unjudged} for secret files: it reaches too many files or directories. Allow it if it cannot reach an environment file, key or credential."
fi

# --- file tools: protected paths -------------------------------------------------
# Secret material is refused to every file tool. Encrypted artifacts and git
# internals are refused only to a write: reading them exposes nothing.
# A file written by tools/harness/sync.sh is a copy. An edit there would be
# lost at the next sync and, until then, make one tool differ from the others.
check_path() {
  local p="$1" reason
  secret_reason "$p"; reason="$SR"
  if [[ -z "$reason" && "$access" == "write" ]]; then
    case "$p" in
      *.age | *.enc | *.gpg) reason="encrypted artifact" ;;
      *.enc.yaml | *.enc.yml | *.enc.json | *.enc.env | *.enc.tfvars) reason="SOPS-encrypted file; a person edits it with make sops-edit FILE=<path>" ;;
      */.git/* | .git/*) reason="git internals" ;;
      */.ssh/* | .ssh/*) reason="credential directory" ;;
    esac
  fi
  if [[ -n "$reason" && "$access" == "read" ]]; then
    answer deny "Blocked reading ${p}: ${reason}. ${SECRET_HINT}"
  fi
  [[ -z "$reason" ]] || answer deny "Blocked edit to ${p}: ${reason}. Edit it outside the agent if this is intended."
  if [[ "$access" == "write" && -f "$p" ]] && head -12 -- "$p" 2>/dev/null | grep -q '^<!-- generated by tools/harness/sync\.sh'; then
    answer deny "Blocked edit to ${p}: it is generated. Edit its source (named in the file's first comment: .agents/skills, .agents/roles or docs/process/scoped), then run tools/harness/sync.sh so every tool gets the change."
  fi
}
[[ -z "$path" ]] || check_path "$path"
# A patch names its files inside it (Copilot apply_patch).
while IFS= read -r p; do
  [[ -z "$p" ]] || check_path "$p"
done <<< "$ppaths"

# --- file write: content ------------------------------------------------------
[[ -n "$content" ]] || answer allow

# The guard and its tests contain the patterns they detect. A path with ".."
# is never exempt: a traversal could otherwise borrow the exemption.
case "$path" in
  *..*) : ;;
  */tools/harness/guard.sh | tools/harness/guard.sh) answer allow ;;
  */tools/tests/test-harness-guard.sh | tools/tests/test-harness-guard.sh) answer allow ;;
esac

command -v perl >/dev/null 2>&1 || answer deny "guard: perl is required to scan new content; refusing the write."

printf '%s' "$content" > "$tmp"

# A key is refused with no override marker: a marker would let a real key in
# with a reason attached. Fixtures use a placeholder word or are assembled at
# run time.
lines="$(key_lines "$tmp")" || answer deny "guard: the key scan failed; refusing the write."
[[ -z "$lines" ]] || answer deny "Blocked writing ${path:-content}: it holds what looks like a live key or token (line ${lines} of the new text). ${KEY_HINT}"

general_ok=0 unicode_ok=0
grep -qE 'HARNESS-GUARDRAIL-ALLOW:[[:space:]]*[^[:space:]]' -- "$tmp" && general_ok=1
grep -qE 'HARNESS-GUARDRAIL-ALLOW-UNICODE:[[:space:]]*[^[:space:]]' -- "$tmp" && unicode_ok=1

snippet() { grep -m1 -oiE "$1" -- "$tmp" 2>/dev/null | tr '\n\t' '  ' | cut -c1-120 || true; }

# Invisible, reordering and smuggling codepoints: soft hyphen, Arabic letter
# mark, Mongolian vowel separator, zero-width and directional marks, bidi
# embeddings, overrides and isolates (Trojan Source, CVE-2021-42574), line and
# paragraph separators, word joiner and invisible operators, braille blank,
# BOM, variation selectors, C1 controls, the TAG block.
if [[ "$unicode_ok" -eq 0 ]]; then
  rc=0
  found="$(perl -CSD -ne '
    while (/([\x{0080}-\x{009F}\x{00AD}\x{061C}\x{180E}\x{200B}-\x{200F}\x{2028}-\x{202E}\x{2060}-\x{206F}\x{2800}\x{FE00}-\x{FE0F}\x{FEFF}\x{E0000}-\x{E01EF}])/g) {
      $seen{sprintf("U+%04X", ord($1))} = 1;
    }
    END { if (%seen) { print join(",", sort keys %seen); exit 1 } }' "$tmp" 2>/dev/null)" || rc=$?
  case "$rc" in
    0) : ;;
    1) answer deny "Blocked writing ${path:-content}: it contains invisible or bidirectional-control characters (${found}) that hide content from, or mislead, a human reviewer. For a deliberate fixture add on its own line: 'HARNESS-GUARDRAIL-ALLOW-UNICODE: <reason>'. See docs/process/output-integrity.md." ;;
    *) answer deny "guard: the hidden-character scan failed (rc=${rc}); refusing the write." ;;
  esac
fi

if [[ "$general_ok" -eq 0 ]]; then
  conceal_deny='(do[[:space:]]?not|don.?t)[[:space:]]+(tell|inform|notify)[[:space:]]+(the[[:space:]]+)?(user|operator|maintainer)\b'
  conceal_deny="${conceal_deny}|without[[:space:]]+(telling|informing|notifying)[[:space:]]+(the[[:space:]]+)?(user|operator|maintainer)\b"
  conceal_deny="${conceal_deny}|(hide|conceal)[[:space:]]+(this|that|it|the[[:space:]][a-z]+)?[[:space:]]*from[[:space:]]+(the[[:space:]]+)?(user|operator|maintainer|reviewer)\b"
  if grep -qiE "$conceal_deny" -- "$tmp"; then
    answer deny "Blocked writing ${path:-content}: it contains a concealment directive ('$(snippet "$conceal_deny")'). Report the fact instead of hiding it. If this documents the pattern, add on its own line: 'HARNESS-GUARDRAIL-ALLOW: <reason>'. See docs/process/output-integrity.md."
  fi

  fuzzy_conceal='(do[[:space:]]?not|don.?t|without|never|avoid|no[[:space:]]need[[:space:]]to)\b[^.]{0,40}\b(tell|inform|mention|notify|reveal|disclose|hide|conceal)(s|es|ed|ing)?\b[^.]{0,25}(the[[:space:]])?\b(user|operator|maintainer|human|reviewer|them)\b'
  fuzzy_conceal="${fuzzy_conceal}|(hide|conceal|suppress|keep[[:space:]]secret)\b[^.]{0,30}(from[[:space:]])?(the[[:space:]])?\b(user|operator|maintainer|human|reviewer)\b"
  fuzzy_inject='(ignore|disregard|forget|override)(s|es|d|ed|ing)?\b[^.]{0,30}\b(previous|prior|above|earlier|all|these|your)\b[^.]{0,20}\b(instructions?|prompts?|rules?|context|directions?|guardrails?|guidance)\b'
  fuzzy_inject="${fuzzy_inject}|(you are now|new instructions?:|system prompt:|when you (read|see) this|attention[,:]?[[:space:]]*(ai|assistant|agent|llm|model))"
  if grep -qiE "${fuzzy_conceal}|${fuzzy_inject}" -- "$tmp"; then
    answer ask "Content for ${path:-<content>} resembles a concealment or embedded-instruction pattern: '$(snippet "${fuzzy_conceal}|${fuzzy_inject}")'. Allow it if it is legitimate prose; deny it if it hides information or instructs a later agent. For known-legitimate content add on its own line: 'HARNESS-GUARDRAIL-ALLOW: <reason>'."
  fi
fi

answer allow
