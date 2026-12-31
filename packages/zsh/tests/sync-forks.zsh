# sync-forks against stand-ins for GitHub. Each fork gets a bare upstream (remote/up/<n>.git) and a
# bare fork of it (remote/hareki/<n>.git), which the URLs sync-forks builds reach through
# url.insteadOf rewrites, plus the fork's clone in $REPOS_DIR, and a gh stub lists their heads.
# Every scenario is one fork in a single listing, synced twice: the second run, on what the first
# left, checks that a sync settles. The rest of the interface follows, on listings of its own

source "$ZT_LIB/helpers.zsh"
source "$ZT_LIB/repos.zsh"
zmodload zsh/zselect

zt_repos
root=$ZT_TMP
# These rewrites send every GitHub URL sync-forks builds to a bare repo here, and a URL they miss
# fails rather than reach the network
cat >>$GIT_CONFIG_GLOBAL <<EOF
[url "file://$root/remote/"]
  insteadOf = https://github.com/
[url "file://$root/remote/hareki/"]
  insteadOf = git@gh-personal:hareki/
EOF

autoload -Uz +X $ZT_PKG/.config/zsh/functions/{sync-forks,print-header}
# Which forks follow upstream's releases is the user's pick, so here the scenarios named release* do
functions[sync-forks]=${(S)functions[sync-forks]/released=\(*\)/'released=(${(M)gh_forks:#release*})'}

# --- Stand-ins

# A dummy token, and GitHub's listing of gh_forks as the GraphQL query's --jq prints it: 8 lines per
# fork, read from the bare repos unless pinned, with every call noted in gh.calls. Named apart from
# sync-forks' locals, which shadow globals for whatever it calls
typeset -a gh_forks
typeset -A gh_pinned
gh() {
  local n
  print -r -- "$1 $2" >>$root/gh.calls
  case $1/$2 in
    auth/token) print -r -- zt-dummy-token ;;
    api/graphql)
      # Side by side, as listing takes several git calls a fork
      for n in $gh_forks; do
        print -r -- "${gh_pinned[$n]-$(listing $n)}" >$root/listed.$n &
      done
      wait
      cat $root/listed.$^gh_forks ;;
    *) print -ru2 -- "gh stub: unexpected gh $*"; return 1 ;;
  esac
}

# listing <n>: name, branch and head of the fork, then of its upstream the name, the tag and commit
# of the latest stable release, both empty without one, and the branch and head
listing() {
  local up=$root/remote/up/$1.git
  local tag=${"$(git -C $up tag -l --sort=-v:refname 'v*[0-9].[0-9]')"%%$'\n'*}
  print -rl -- $1 main $(git -C $root/remote/hareki/$1.git rev-parse main) \
    up/$1 "$tag" "${tag:+$(git -C $up rev-parse $tag)}" main $(git -C $up rev-parse main)
}

# pin <n>: the listing keeps showing the fork as it is now
pin() {
  gh_pinned[$1]=$(listing $1)
}

# Logs what sync-forks sends over the network while net_log is set: clones, pushes and fetches, but
# `fetch .`, which moves a branch locally. And the signals the calling shell ignores, which a fork's
# job would pass on to its git calls. With width set, a clone waits at the gate first
git() {
  (( ! width )) || [[ $1 != clone ]] || gate ${@[-1]:t}
  if [[ -n $net_log ]]; then
    local -a args=(${@[2,-1]:#-*})
    case $1 in
      clone) print -r -- "${args[-1]:t} clone" ;;
      push) print -r -- "${PWD:t} push" ;;
      fetch) [[ $args[1] == . ]] || print -r -- "${PWD:t} fetch ${args[1]/#https:*/upstream}" ;;
    esac >>$net_log
    trap >>$root/ignored
  fi
  command git "$@"
}

# gate <n>: holds fork <n>'s sync in its clone until $width syncs are held side by side. The one
# that completes the set leaves a too-wide run the time to start more, notes in in-flight how many
# are held by then, and opens the gate for all. A set that never completes opens it after 2s.
# Silent, since sync-forks reads a clone's output
typeset -i width=0
gate() {
  local -a held
  : >$root/held/$1
  repeat 200; do
    [[ ! -e $root/open ]] || return 0
    held=($root/held/*(N))
    if (( $#held >= width )) && mkdir $root/opening 2>/dev/null; then
      zselect -t 30
      break
    fi
    zselect -t 1
  done
  held=($root/held/*(N))
  print -r -- $#held >$root/in-flight
  : >$root/open
}

# --- Scratch repos

# upstream_commit/fork_commit <n> <subject> <file> <line>: a commit of <file>, holding just <line>,
# pushed to the upstream or the fork from its work clone
upstream_commit() {
  zt_commit $root/work/up/$1 "${@[2,-1]}" && git -C $root/work/up/$1 push -q origin HEAD:main
}
fork_commit() {
  zt_commit $root/work/hareki/$1 "${@[2,-1]}" && git -C $root/work/hareki/$1 push -q origin HEAD:main
}

# A bare repo at u1 and its work tree, built once: new_fork copies them, as building them for each
# fork takes 7 git calls
git init -q $root/set/work &&
  zt_commit $root/set/work u1 shared.txt base &&
  git clone -q --bare $root/set/work $root/set/bare.git &&
  mkdir -p $root/{remote,work}/{up,hareki} || exit 1

# new_fork <n>: upstream up/<n> at u1, its fork hareki/<n> and a work clone of each
new_fork() {
  local up=$root/remote/up/$1.git fork=$root/remote/hareki/$1.git
  cp -cR $root/set/bare.git $up && cp -cR $root/set/bare.git $fork &&
    cp -cR $root/set/work $root/work/up/$1 && cp -cR $root/set/work $root/work/hareki/$1 &&
    git -C $root/work/up/$1 remote add origin $up &&
    git -C $root/work/hareki/$1 remote add origin $fork
}

# current <n>: the fork's own commit f1 on upstream's head
current() {
  new_fork $1 && fork_commit $1 f1 fork.txt f1
}

# behind <n>: then upstream moves on with u2, which touches another file
behind() {
  current $1 && upstream_commit $1 u2 upstream.txt u2
}

# conflicting <n>: the fork's f1, then upstream's u2, change the same line
conflicting() {
  new_fork $1 && fork_commit $1 f1 shared.txt fork && upstream_commit $1 u2 shared.txt upstream
}

# merge_upstream <n>: the fork merges upstream's head, the way the wei/pull app synced forks
merge_upstream() {
  local work=$root/work/hareki/$1
  git -C $work fetch -q $root/remote/up/$1.git main &&
    git -C $work merge -q --no-edit -m merge FETCH_HEAD &&
    git -C $work push -q origin HEAD:main
}

# release <n> <tag> [<file>]: upstream's next commit, <tag> names it and upstream moves on past it,
# up to a prerelease
release() {
  upstream_commit $1 $2 ${3:-upstream.txt} $2 &&
    git -C $root/work/up/$1 push -q origin HEAD:refs/tags/$2 &&
    upstream_commit $1 $2+ later.txt $2+ &&
    git -C $root/work/up/$1 push -q origin HEAD:refs/tags/${2%.*}.9-beta.1
}

# fork_at <n> <rev>: the fork fast-forwarded to upstream's <rev>
fork_at() {
  git -C $root/work/hareki/$1 pull -q $root/remote/up/$1.git $2 &&
    git -C $root/work/hareki/$1 push -q origin HEAD:main
}

# clone_fork <n>: the fork's clone in $REPOS_DIR, laid out like those sync-forks makes
clone_fork() {
  git clone -q git@gh-personal:hareki/$1.git $REPOS_DIR/$1 &&
    git -C $REPOS_DIR/$1 remote add upstream https://github.com/up/$1.git
}

# in_clone <n> <git args>: git in the fork's clone
in_clone() {
  git -C $REPOS_DIR/$1 "${@[2,-1]}"
}

# rebased_locally <n>: the clone's main rebased onto upstream's head by hand, keeping the fork's
# line, and not pushed
rebased_locally() {
  in_clone $1 fetch -q upstream &&
    in_clone $1 reset -q --hard upstream/main &&
    zt_commit $REPOS_DIR/$1 f1 shared.txt fork
}

# --- Checks

typeset -A want_line want_state
# expect <n> <line in run 1> <state after it> [<line in run 2> [<state after it>]]: puts the fork in
# the listing, with its report line past "<n>: ", and its state (see state). Without a line for run 2, it reports what
# run 1 did, and without a state after it, it must leave the fork's repos exactly as run 1 did
expect() {
  gh_forks+=($1)
  want_line[1/$1]=$2 want_state[1/$1]=$3 want_line[2/$1]=${4-$2}
  (( $# < 5 )) || want_state[2/$1]=$5
}

# run_sync <run> <sync-forks args>: sync-forks into <run>.out and <run>.err, its network use into
# <run>.net, its exit status into rc
run_sync() {
  local net_log=$root/$1.net
  : >$net_log
  sync-forks "${@[2,-1]}" >$root/$1.out 2>$root/$1.err
  rc=$?
}

# plain <file>: a run's output without SGR escapes, and the oid in a refused push's line masked
plain() {
  setopt local_options extended_glob
  local text=$(t_plain $1)
  print -r -- "${text//[0-9a-f](#c40)/<oid>}"
}

# report <run>: the header, then each fork's line expected in <run>
report() {
  local n
  print -rl -- '' '======== Syncing forks of hareki ========'
  for n in $gh_forks; do
    print -r -- "$n: $want_line[$1/$n]"
  done
}

# network <run>: the run's network calls, a line per fork in listing order
network() {
  local fork call
  local -A calls
  while read -r fork call; do
    calls[$fork]+=${calls[$fork]:+, }$call
  done <$root/$1.net
  for fork in $gh_forks; do
    (( ! $+calls[$fork] )) || print -r -- "$fork: $calls[$fork]"
  done
}

# subjects <repo> <rev>: the subjects of the commits leading to <rev>, oldest first
subjects() {
  print -r -- ${(f)"$(git -C $1 log --first-parent --reverse --format=%s $2)"}
}

# state <n>: the fork's branch and tags on GitHub and the clone's branch as their subjects
# (main=github: the very commit on GitHub), the clone's HEAD, a rebase in progress there and its
# uncommitted changes
state() {
  local fork=$root/remote/hareki/$1.git clone=$REPOS_DIR/$1 tag head changes
  local -a out=(github=none)
  if [[ -d $fork ]]; then
    out=("github=$(subjects $fork main)")
    for tag in $(git -C $fork tag); do
      out+=("$tag=$(subjects $fork $tag)")
    done
  fi
  if [[ ! -d $clone ]]; then
    out+=(clone=none)
  else
    if [[ $(git -C $clone rev-parse main) == $(git -C $fork rev-parse main 2>/dev/null) ]]; then
      out+=(main=github)
    else
      out+=("main=$(subjects $clone main)")
    fi
    head=$(git -C $clone symbolic-ref -q --short HEAD) || head=detached
    out+=(HEAD=$head $clone/.git/rebase-*(N:t))
    changes=$(git -C $clone status --porcelain -uno)
    [[ -n $changes ]] && out+=("changes=${(j:,:)${${(f)changes}# }}")
  fi
  print -r -- ${(j:; :)out}
}

# snapshot <n>: all of the fork's that a run could move, oids and all: the refs on GitHub and in the
# clone, the clone's HEAD, its worktree and a rebase in progress there
snapshot() {
  local clone=$REPOS_DIR/$1
  git -C $root/remote/hareki/$1.git for-each-ref 2>/dev/null
  [[ -d $clone ]] || return 0
  git -C $clone for-each-ref
  git -C $clone status --porcelain=v2 --branch
  print -rl -- $clone/.git/rebase-*(N:t)
}

# observe <run>: every fork's state and snapshot after <run>, into <run>.state.<n> and
# <run>.snapshot.<n>. Side by side, as they take ~9 git calls a fork
observe() {
  local n
  for n in $gh_forks; do
    { state $n >$root/$1.state.$n; snapshot $n >$root/$1.snapshot.$n } &
  done
  wait
}

# --- Scenarios, in listing order. Their repos are built side by side, as that takes most of the
# test's time, bar those of a pinned fork: a job couldn't set gh_pinned

# Up to date: upstream has nothing the fork lacks, and neither side is fetched
{
  current uptodate
  clone_fork uptodate
} &
expect uptodate 'up to date' 'github=u1 f1; main=github; HEAD=main'

# Behind upstream: rebased, pushed, and the clone's checked-out branch reset onto it
{
  behind rebase
  clone_fork rebase
} &
expect rebase \
  'synced with up/rebase:main (rebase), pulled main in ~/repos/rebase' \
  'github=u1 u2 f1; main=github; HEAD=main' \
  'up to date'

# ...with another branch checked out in the clone, so only the ref moves
{
  behind rebase-other
  clone_fork rebase-other
  in_clone rebase-other switch -qc other
} &
expect rebase-other \
  'synced with up/rebase-other:main (rebase), pulled main in ~/repos/rebase-other' \
  'github=u1 u2 f1; main=github; HEAD=other' \
  'up to date'

# ...with local changes in the clone, which stays put. In run 2 only the reflog still shows that the
# clone's branch was on origin (--fork-point), which keeps it "local changes", not "diverged"
{
  behind rebase-dirty
  clone_fork rebase-dirty
  print local >>$REPOS_DIR/rebase-dirty/shared.txt
} &
expect rebase-dirty \
  'synced with up/rebase-dirty:main (rebase), not pulled, local changes' \
  'github=u1 u2 f1; main=u1 f1; HEAD=main; changes=M shared.txt' \
  'up to date, not pulled, local changes'

# ...with local changes that are gone by run 2, which pulls then
{
  behind rebase-cleaned
  clone_fork rebase-cleaned
  print local >>$REPOS_DIR/rebase-cleaned/shared.txt
} &
expect rebase-cleaned \
  'synced with up/rebase-cleaned:main (rebase), not pulled, local changes' \
  'github=u1 u2 f1; main=u1 f1; HEAD=main; changes=M shared.txt' \
  'up to date, pulled main in ~/repos/rebase-cleaned' \
  'github=u1 u2 f1; main=github; HEAD=main'

# ...with a commit on the clone's branch that origin never had
{
  behind rebase-ahead
  clone_fork rebase-ahead
  zt_commit $REPOS_DIR/rebase-ahead local local.txt local
} &
expect rebase-ahead \
  'synced with up/rebase-ahead:main (rebase), not pulled, diverged from origin/main' \
  'github=u1 u2 f1; main=u1 f1 local; HEAD=main' \
  'up to date, not pulled, diverged from origin/main'

# No commits of its own: fast-forwarded
{
  new_fork ff
  upstream_commit ff u2 upstream.txt u2
  clone_fork ff
} &
expect ff \
  'synced with up/ff:main (fast-forward), pulled main in ~/repos/ff' \
  'github=u1 u2; main=github; HEAD=main' \
  'up to date'

# Upstream took the fork's change as a commit of its own: f1 comes out empty and is dropped, which
# leaves the fork at upstream's head
{
  current absorbed
  upstream_commit absorbed u2 fork.txt f1
  clone_fork absorbed
} &
expect absorbed \
  'synced with up/absorbed:main (rebase), pulled main in ~/repos/absorbed' \
  'github=u1 u2; main=github; HEAD=main' \
  'up to date'

# A conflict: GitHub keeps the fork, and the rebase starts in the clone, which stops on it
{
  conflicting conflict
  clone_fork conflict
} &
expect conflict \
  'rebase conflict with up/conflict:main, rebasing in ~/repos/conflict' \
  'github=u1 f1; main=github; HEAD=detached; rebase-merge; changes=UU shared.txt'

# ...with another branch checked out in the clone
{
  conflicting conflict-other
  clone_fork conflict-other
  in_clone conflict-other switch -qc other
} &
expect conflict-other \
  'rebase conflict with up/conflict-other:main, not rebased, main not checked out' \
  'github=u1 f1; main=github; HEAD=other'

# ...with local changes in the clone
{
  conflicting conflict-dirty
  clone_fork conflict-dirty
  print local >>$REPOS_DIR/conflict-dirty/shared.txt
} &
expect conflict-dirty \
  'rebase conflict with up/conflict-dirty:main, not rebased, local changes' \
  'github=u1 f1; main=github; HEAD=main; changes=M shared.txt'

# ...with the rebase already stopped in the clone, by the other backend (rebase-apply)
{
  conflicting conflict-rebasing
  clone_fork conflict-rebasing
  in_clone conflict-rebasing fetch -q upstream
  in_clone conflict-rebasing rebase -q --apply upstream/main >/dev/null 2>&1
} &
expect conflict-rebasing \
  'rebase conflict with up/conflict-rebasing:main, rebasing in ~/repos/conflict-rebasing' \
  'github=u1 f1; main=github; HEAD=detached; rebase-apply; changes=UU shared.txt'

# ...with the rebase finished in the clone, not pushed
{
  conflicting conflict-unpushed
  clone_fork conflict-unpushed
  rebased_locally conflict-unpushed
} &
expect conflict-unpushed \
  'rebase conflict with up/conflict-unpushed:main, unpushed rebase in ~/repos/conflict-unpushed' \
  'github=u1 f1; main=u1 u2 f1; HEAD=main'

# ...finished and not pushed, then upstream moved on again: rebased once more, onto u3
{
  conflicting conflict-moved
  clone_fork conflict-moved
  rebased_locally conflict-moved
  upstream_commit conflict-moved u3 upstream.txt u3
} &
expect conflict-moved \
  'rebase conflict with up/conflict-moved:main, unpushed rebase in ~/repos/conflict-moved' \
  'github=u1 f1; main=u1 u2 u3 f1; HEAD=main'

# ...with the rebase finished in the clone by skipping the fork's only commit, not pushed. Local
# changes don't matter to a finished one
{
  conflicting conflict-skipped
  clone_fork conflict-skipped
  in_clone conflict-skipped fetch -q upstream
  in_clone conflict-skipped reset -q --hard upstream/main
  print local >>$REPOS_DIR/conflict-skipped/shared.txt
} &
expect conflict-skipped \
  'rebase conflict with up/conflict-skipped:main, unpushed rebase in ~/repos/conflict-skipped' \
  'github=u1 f1; main=u1 u2; HEAD=main; changes=M shared.txt'

# ...with a merge of upstream in the clone in place of a rebase, not pushed
{
  conflicting conflict-merged
  clone_fork conflict-merged
  in_clone conflict-merged fetch -q upstream
  in_clone conflict-merged merge -q -s ours -m merge upstream/main
} &
expect conflict-merged \
  'rebase conflict with up/conflict-merged:main, unpushed rebase in ~/repos/conflict-merged' \
  'github=u1 f1; main=u1 f1 merge; HEAD=main'

# ...with a commit in the clone that the fork lacks, and one the other way round
{
  conflicting conflict-diverged
  clone_fork conflict-diverged
  zt_commit $REPOS_DIR/conflict-diverged local local.txt local
  fork_commit conflict-diverged f2 fork.txt f2
} &
expect conflict-diverged \
  'rebase conflict with up/conflict-diverged:main, not pulled, diverged from origin/main' \
  'github=u1 f1 f2; main=u1 f1 local; HEAD=main'

# ...with the clone behind the fork, which got its commit from elsewhere: pulled first, or the rebase
# would go without that commit
{
  new_fork conflict-behind
  clone_fork conflict-behind
  fork_commit conflict-behind f1 shared.txt fork
  upstream_commit conflict-behind u2 shared.txt upstream
} &
expect conflict-behind \
  'rebase conflict with up/conflict-behind:main, pulled main in ~/repos/conflict-behind, rebasing in ~/repos/conflict-behind' \
  'github=u1 f1; main=github; HEAD=detached; rebase-merge; changes=UU shared.txt' \
  'rebase conflict with up/conflict-behind:main, rebasing in ~/repos/conflict-behind'

# ...and since rebased there, so that the clone's branch sits on an older upstream
{
  new_fork conflict-stale
  fork_commit conflict-stale f1 shared.txt fork
  clone_fork conflict-stale
  upstream_commit conflict-stale u2 upstream.txt u2
  git -C $root/work/hareki/conflict-stale pull -q --rebase $root/remote/up/conflict-stale.git main
  git -C $root/work/hareki/conflict-stale push -q --force origin HEAD:main
  fork_commit conflict-stale f2 fork.txt f2
  upstream_commit conflict-stale u3 shared.txt upstream
} &
expect conflict-stale \
  'rebase conflict with up/conflict-stale:main, pulled main in ~/repos/conflict-stale, rebasing in ~/repos/conflict-stale' \
  'github=u1 u2 f1 f2; main=github; HEAD=detached; rebase-merge; changes=UU shared.txt' \
  'rebase conflict with up/conflict-stale:main, rebasing in ~/repos/conflict-stale'

# Upstream's new head can't be fetched: its repo is gone since GitHub listed it
behind upstream-gone
clone_fork upstream-gone
pin upstream-gone
rm -rf $root/remote/up/upstream-gone.git
expect upstream-gone \
  "failed, fatal: '$root/remote/up/upstream-gone.git' does not appear to be a git repository" \
  'github=u1 f1; main=github; HEAD=main'

# The lease: the fork gains f2 after GitHub listed it at f1, so the push is refused. Run 2 lists it
# afresh and syncs it
behind lease
clone_fork lease
pin lease
fork_commit lease f2 fork.txt f2
expect lease \
  'failed, ! [rejected]        <oid> -> main (stale info)' \
  'github=u1 f1 f2; main=u1 f1; HEAD=main' \
  'synced with up/lease:main (rebase), pulled main in ~/repos/lease' \
  'github=u1 u2 f1 f2; main=github; HEAD=main'

# A merge among the fork's own commits, which git replay can't rebase
{
  behind merged
  merge_upstream merged
  upstream_commit merged u3 upstream.txt u3
  clone_fork merged
} &
expect merged \
  'failed, fatal: replaying merge commits is not supported yet!' \
  'github=u1 f1 merge; main=github; HEAD=main'

# ...unless that merge has all of upstream's
{
  behind merged-level
  merge_upstream merged-level
  clone_fork merged-level
} &
expect merged-level 'up to date' 'github=u1 f1 merge; main=github; HEAD=main'

# A commit taken back off the fork, but not off the clone's branch
{
  current taken-back
  clone_fork taken-back
  zt_commit $REPOS_DIR/taken-back f2 fork.txt f2
  in_clone taken-back push -q
  in_clone taken-back push -q --force origin HEAD~1:main
} &
expect taken-back 'up to date' 'github=u1 f1; main=u1 f1 f2; HEAD=main'

# The fork's commits squashed into one without a parent, which shares no history with upstream's
{
  new_fork orphan
  git -C $root/work/hareki/orphan switch -q --orphan squashed
  zt_commit $root/work/hareki/orphan f1 fork.txt f1
  git -C $root/work/hareki/orphan push -q --force origin HEAD:main
  clone_fork orphan
} &
expect orphan \
  'synced with up/orphan:main (rebase), pulled main in ~/repos/orphan' \
  'github=u1 f1; main=github; HEAD=main' \
  'up to date'

# No clone: cloned, then synced like the rest
{
  behind uncloned
} &
expect uncloned \
  'synced with up/uncloned:main (rebase), cloned to ~/repos/uncloned, pulled main in ~/repos/uncloned' \
  'github=u1 u2 f1; main=github; HEAD=main' \
  'up to date'

# Where the fork's clone would be, a clone of a same-named repo (upstream's): left alone
{
  behind foreign
  git clone -q https://github.com/up/foreign.git $REPOS_DIR/foreign
} &
expect foreign \
  "failed, ~/repos/foreign isn't a clone of hareki/foreign" \
  'github=u1 f1; main=u1 u2; HEAD=main'

# An empty fork, listed with empty lines for its branch. Not last, so the fork after it would shift
# into the wrong fields if those lines got lost
gh_pinned[empty]=$'empty\n\n\nup/empty\n\n\n\n'
expect empty 'failed, no commits to sync' 'github=none; clone=none'

# On the ignore list: neither cloned nor fast-forwarded
{
  new_fork eagle.nvim
  upstream_commit eagle.nvim u2 upstream.txt u2
} &
expect eagle.nvim 'ignored' 'github=u1; clone=none'

# Forks that followed the default branch until they joined the released list, past upstream's
# release: back to it, with only their own commits
{
  new_fork release-back
  release release-back v1.0.0
  fork_at release-back main
  fork_commit release-back f1 fork.txt f1
  fork_commit release-back f2 fork.txt f2
  clone_fork release-back
} &
expect release-back \
  'synced with up/release-back:v1.0.0 (rebase), pulled main in ~/repos/release-back' \
  'github=u1 v1.0.0 f1 f2; v1.0.0=u1 v1.0.0 f1 f2; main=github; HEAD=main' \
  'up to date'

# ...where the fork's commit builds on one of upstream's past the release
{
  new_fork release-conflict
  release release-conflict v1.0.0
  fork_at release-conflict main
  fork_commit release-conflict f1 later.txt f1
  clone_fork release-conflict
} &
expect release-conflict \
  'rebase conflict with up/release-conflict:v1.0.0, rebasing in ~/repos/release-conflict' \
  'github=u1 v1.0.0 v1.0.0+ f1; main=github; HEAD=detached; rebase-merge; changes=DU later.txt'

# ...with no commits of its own
{
  new_fork release-reset
  release release-reset v1.0.0
  fork_at release-reset main
  clone_fork release-reset
} &
expect release-reset \
  'synced with up/release-reset:v1.0.0 (rebase), pulled main in ~/repos/release-reset' \
  'github=u1 v1.0.0; v1.0.0=u1 v1.0.0; main=github; HEAD=main' \
  'up to date'

# ...and a clone with an unpushed one, on top of what upstream hasn't released
{
  new_fork release-ahead
  release release-ahead v1.0.0
  fork_at release-ahead main
  clone_fork release-ahead
  zt_commit $REPOS_DIR/release-ahead local local.txt local
} &
expect release-ahead \
  'synced with up/release-ahead:v1.0.0 (rebase), not pulled, diverged from origin/main' \
  'github=u1 v1.0.0; v1.0.0=u1 v1.0.0; main=u1 v1.0.0 v1.0.0+ local; HEAD=main' \
  'up to date, not pulled, diverged from origin/main'

# ...for the second time since that release, whose tag stays on the first one's commits
{
  new_fork release-tagged
  release release-tagged v1.0.0
  fork_at release-tagged v1.0.0
  git -C $root/work/hareki/release-tagged push -q origin HEAD:refs/tags/v1.0.0
  fork_at release-tagged main
  fork_commit release-tagged f1 fork.txt f1
  clone_fork release-tagged
} &
expect release-tagged \
  'synced with up/release-tagged:v1.0.0 (rebase), pulled main in ~/repos/release-tagged' \
  'github=u1 v1.0.0 f1; v1.0.0=u1 v1.0.0; main=github; HEAD=main' \
  'up to date'

# ...where the fork was on the release already, but merged the default branch into it
{
  new_fork release-merged
  release release-merged v1.0.0
  fork_at release-merged v1.0.0
  fork_commit release-merged f1 fork.txt f1
  merge_upstream release-merged
  clone_fork release-merged
} &
expect release-merged \
  'failed, fatal: replaying merge commits is not supported yet!' \
  'github=u1 v1.0.0 f1 merge; main=github; HEAD=main'

# ...whose upstream tags its releases on commits off the default branch
{
  new_fork release-branched
  git -C $root/work/up/release-branched switch -qc v1
  zt_commit $root/work/up/release-branched v1.0.0 version.txt v1.0.0
  git -C $root/work/up/release-branched push -q origin HEAD:refs/tags/v1.0.0
  git -C $root/work/up/release-branched switch -q main
  upstream_commit release-branched u2 upstream.txt u2
  fork_at release-branched main
  fork_commit release-branched f1 fork.txt f1
  clone_fork release-branched
} &
expect release-branched \
  'synced with up/release-branched:v1.0.0 (rebase), pulled main in ~/repos/release-branched' \
  'github=u1 v1.0.0 f1; v1.0.0=u1 v1.0.0 f1; main=github; HEAD=main' \
  'up to date'

# ...whose upstream has never released
{
  current release-none
} &
expect release-none 'failed, up/release-none has no stable release' 'github=u1 f1; clone=none'

# --- Run 1, side by side as a real run goes

# The same in both runs
conflicts='
==> Rebase conflicts, finish them in the clone and force-push, or add the fork to the ignore list:
  https://github.com/hareki/conflict: rebasing in ~/repos/conflict
  https://github.com/hareki/conflict-other: not rebased, main not checked out
  https://github.com/hareki/conflict-dirty: not rebased, local changes
  https://github.com/hareki/conflict-rebasing: rebasing in ~/repos/conflict-rebasing
  https://github.com/hareki/conflict-unpushed: unpushed rebase in ~/repos/conflict-unpushed
  https://github.com/hareki/conflict-moved: unpushed rebase in ~/repos/conflict-moved
  https://github.com/hareki/conflict-skipped: unpushed rebase in ~/repos/conflict-skipped
  https://github.com/hareki/conflict-merged: unpushed rebase in ~/repos/conflict-merged
  https://github.com/hareki/conflict-diverged: not pulled, diverged from origin/main'
# These two are pulled in run 1 only
for n in behind stale; do
  pulled+="
  https://github.com/hareki/conflict-$n: pulled main in ~/repos/conflict-$n, rebasing in ~/repos/conflict-$n"
  settled+="
  https://github.com/hareki/conflict-$n: rebasing in ~/repos/conflict-$n"
done

wait
run_sync 1
t_eq 'run 1: exit status' $rc 1
t_eq 'run 1: Ctrl-C reaches a sync' "$(<$root/ignored)" ''
t_unordered 'run 1: stdout, a line per fork, the synced forks and the tally' "$(plain $root/1.out)" "$(report 1)

==> Synced with upstream:
  https://github.com/hareki/rebase: pulled main in ~/repos/rebase
  https://github.com/hareki/rebase-other: pulled main in ~/repos/rebase-other
  https://github.com/hareki/rebase-dirty: not pulled, local changes
  https://github.com/hareki/rebase-cleaned: not pulled, local changes
  https://github.com/hareki/rebase-ahead: not pulled, diverged from origin/main
  https://github.com/hareki/ff: pulled main in ~/repos/ff
  https://github.com/hareki/absorbed: pulled main in ~/repos/absorbed
  https://github.com/hareki/orphan: pulled main in ~/repos/orphan
  https://github.com/hareki/uncloned: cloned to ~/repos/uncloned, pulled main in ~/repos/uncloned
  https://github.com/hareki/release-back: pulled main in ~/repos/release-back
  https://github.com/hareki/release-reset: pulled main in ~/repos/release-reset
  https://github.com/hareki/release-ahead: not pulled, diverged from origin/main
  https://github.com/hareki/release-tagged: pulled main in ~/repos/release-tagged
  https://github.com/hareki/release-branched: pulled main in ~/repos/release-branched

==> 14 synced, 3 up to date, 1 ignored, 12 conflicting, 7 failed, 1 cloned, 12 pulled, 5 not pulled, 5 rebasing, 4 unpushed, 2 not rebased"
t_unordered 'run 1: stderr, the conflicts, failures and clones not pulled' "$(plain $root/1.err)" "$conflicts$pulled
  https://github.com/hareki/release-conflict: rebasing in ~/repos/release-conflict

==> Failed to sync:
  upstream-gone: fatal: '$root/remote/up/upstream-gone.git' does not appear to be a git repository
  lease: ! [rejected]        <oid> -> main (stale info)
  merged: fatal: replaying merge commits is not supported yet!
  foreign: ~/repos/foreign isn't a clone of hareki/foreign
  empty: no commits to sync
  release-merged: fatal: replaying merge commits is not supported yet!
  release-none: up/release-none has no stable release

==> Clones not pulled:
  ~/repos/rebase-dirty: local changes
  ~/repos/rebase-cleaned: local changes
  ~/repos/rebase-ahead: diverged from origin/main
  ~/repos/conflict-diverged: diverged from origin/main
  ~/repos/release-ahead: diverged from origin/main"
# Only a side that moved since its clone last saw it costs a fetch
t_lines 'run 1: network use' "$(network 1)" "\
rebase: fetch upstream, push
rebase-other: fetch upstream, push
rebase-dirty: fetch upstream, push
rebase-cleaned: fetch upstream, push
rebase-ahead: fetch upstream, push
ff: fetch upstream, push
absorbed: fetch upstream, push
conflict: fetch upstream
conflict-other: fetch upstream
conflict-dirty: fetch upstream
conflict-moved: fetch upstream
conflict-diverged: fetch origin, fetch upstream
conflict-behind: fetch origin, fetch upstream
conflict-stale: fetch origin, fetch upstream
upstream-gone: fetch upstream
lease: fetch upstream, push
merged: fetch upstream
orphan: fetch upstream, push
uncloned: clone, fetch upstream, push
release-back: fetch upstream, push
release-conflict: fetch upstream
release-reset: fetch upstream, push
release-ahead: fetch upstream, push
release-tagged: fetch upstream, push
release-merged: fetch upstream
release-branched: fetch upstream, push"

observe 1
for n in $gh_forks; do
  t_eq "$n: after run 1" "$(<$root/1.state.$n)" "$want_state[1/$n]"
done
t_eq "conflict-stale: the clone's rebase has the fork's commits only" \
  "$(awk '/^pick/ {print $NF}' $REPOS_DIR/conflict-stale/.git/rebase-merge/{done,git-rebase-todo})" $'f1\nf2'
t_eq 'uncloned: cloned with an SSH origin and an HTTPS upstream' \
  "$(in_clone uncloned config remote.origin.url) $(in_clone uncloned config remote.upstream.url)" \
  'git@gh-personal:hareki/uncloned.git https://github.com/up/uncloned.git'

# --- Run 2, on what run 1 left, but for rebase-cleaned's changes and the lease fork's listing. One
# fork at a time, so its reports come in listing order

in_clone rebase-cleaned checkout -q -- shared.txt
unset 'gh_pinned[lease]'

run_sync 2 -j 1
t_eq 'run 2: exit status' $rc 1
t_lines 'run 2: stdout, a line per fork, the synced forks and the tally' "$(plain $root/2.out)" "$(report 2)

==> Synced with upstream:
  https://github.com/hareki/lease: pulled main in ~/repos/lease

==> 1 synced, 17 up to date, 1 ignored, 12 conflicting, 6 failed, 2 pulled, 4 not pulled, 5 rebasing, 4 unpushed, 2 not rebased"
t_lines 'run 2: stderr, the conflicts, failures and clones not pulled' "$(plain $root/2.err)" "$conflicts$settled
  https://github.com/hareki/release-conflict: rebasing in ~/repos/release-conflict

==> Failed to sync:
  upstream-gone: fatal: '$root/remote/up/upstream-gone.git' does not appear to be a git repository
  merged: fatal: replaying merge commits is not supported yet!
  foreign: ~/repos/foreign isn't a clone of hareki/foreign
  empty: no commits to sync
  release-merged: fatal: replaying merge commits is not supported yet!
  release-none: up/release-none has no stable release

==> Clones not pulled:
  ~/repos/rebase-dirty: local changes
  ~/repos/rebase-ahead: diverged from origin/main
  ~/repos/conflict-diverged: diverged from origin/main
  ~/repos/release-ahead: diverged from origin/main"
# Up-to-date forks cost no fetch: only the fork that moved and the failed fetch's retry go out
t_lines 'run 2: network use' "$(network 2)" "\
upstream-gone: fetch upstream
lease: fetch origin, push"

observe 2
for n in $gh_forks; do
  if (( $+want_state[2/$n] )); then
    t_eq "$n: after run 2" "$(<$root/2.state.$n)" "$want_state[2/$n]"
  else
    t_lines "$n: run 2 left it as run 1 did" "$(<$root/2.snapshot.$n)" "$(<$root/1.snapshot.$n)"
  fi
done

# --- The rest of the interface

# Anything that isn't an option is refused before a fork is listed: `sync-forks <fork>` would
# otherwise sync every fork. On an empty listing, as a -j 0 that got past its check never returns
# once a fork's sync has started
gh_forks=()
: >$root/gh.calls
run_sync named rebase
t_eq 'a fork name: exit status' $rc 1
t_match 'a fork name: the usage' "$(<$root/named.out)" 'Usage: sync-forks *'
run_sync zero -j 0
t_eq '-j 0: exit status' $rc 1
t_match '-j 0: the usage' "$(<$root/zero.out)" 'Usage: sync-forks *'
run_sync help --help
t_eq '--help: exit status' $rc 0
t_match '--help: the usage' "$(<$root/help.out)" 'Usage: sync-forks *'
t_eq 'none of the three listed a fork or reached the network' \
  "$(<$root/gh.calls)$(<$root/named.net)$(<$root/zero.net)$(<$root/help.net)" ''

# --no-local-rebase: the conflict of the `conflict` scenario, with the clone left as it is
conflicting no-local
clone_fork no-local
gh_forks=(no-local)
want_line[no-local/no-local]='rebase conflict with up/no-local:main'
run_sync no-local --no-local-rebase
t_eq '--no-local-rebase: exit status' $rc 1
t_lines '--no-local-rebase: only the conflict is reported' "$(plain $root/no-local.out)" "$(report no-local)

==> 1 conflicting"
t_eq '--no-local-rebase: no rebase starts in the clone' "$(state no-local)" 'github=u1 f1; main=github; HEAD=main'

# --- A fork from one release to the next

# released <what> <run> <exit status> <report line> <state>: a run on the fork `released` alone
released() {
  gh_forks=(released)
  run_sync $2
  local -a lines=(${(f)"$(plain $root/$2.out)"})
  t_eq "$1: exit status" $rc $3
  t_eq "$1: the report" ${(M)lines:#released:*} "released: $4"
  t_eq "$1: the fork and its clone" "$(state released)" $5
}

new_fork released
release released v1.0.0
fork_at released v1.0.0
fork_commit released f1 shared.txt f1
git -C $root/work/hareki/released push -q origin HEAD:refs/tags/v1.0.0
clone_fork released

released 'no new release' release-none 0 'up to date' \
  'github=u1 v1.0.0 f1; v1.0.0=u1 v1.0.0 f1; main=github; HEAD=main'

release released v1.1.0
tagged='v1.0.0=u1 v1.0.0 f1; v1.1.0=u1 v1.0.0 v1.0.0+ v1.1.0 f1'
released 'a new release' release-new 0 \
  'synced with up/released:v1.1.0 (rebase), pulled main in ~/repos/released' \
  "github=u1 v1.0.0 v1.0.0+ v1.1.0 f1; $tagged; main=github; HEAD=main"
# A pull brings only the tags the clone lacks
in_clone released pull -q
t_eq "a new release: its tag in the clone is upstream's" \
  "$(subjects $REPOS_DIR/released v1.1.0)" 'u1 v1.0.0 v1.0.0+ v1.1.0'

# A conflict leaves the tag for the first sync after the rebase was finished and pushed by hand
release released v2.0.0 shared.txt
upto=(u1 v1.0.0 v1.0.0+ v1.1.0 v1.1.0+ v2.0.0 f1)
released 'a release that conflicts' release-conflict 1 \
  'rebase conflict with up/released:v2.0.0, rebasing in ~/repos/released' \
  "github=u1 v1.0.0 v1.0.0+ v1.1.0 f1; $tagged; main=github; HEAD=detached; rebase-merge; changes=UU shared.txt"
print f1 >$REPOS_DIR/released/shared.txt
in_clone released add shared.txt
GIT_EDITOR=true in_clone released rebase --continue >/dev/null 2>&1
released 'its rebase, finished but not pushed' release-unpushed 1 \
  'rebase conflict with up/released:v2.0.0, unpushed rebase in ~/repos/released' \
  "github=u1 v1.0.0 v1.0.0+ v1.1.0 f1; $tagged; main=$upto; HEAD=main"
in_clone released push -q --force
released 'its rebase, pushed by hand' release-finished 0 \
  'synced with up/released:v2.0.0 (tag)' "github=$upto; $tagged; v2.0.0=$upto; main=github; HEAD=main"
released 'after that' release-settled 0 'up to date' \
  "github=$upto; $tagged; v2.0.0=$upto; main=github; HEAD=main"

# The next release is off the default branch too, and the last one's commit isn't the fork's to keep
gh_forks=(release-branched)
git -C $root/work/up/release-branched switch -qc v2
zt_commit $root/work/up/release-branched v2.0.0 version.txt v2.0.0
git -C $root/work/up/release-branched push -q origin HEAD:refs/tags/v2.0.0
run_sync branched
t_eq 'release-branched: the next release' "$(state release-branched)" \
  'github=u1 u2 v2.0.0 f1; v1.0.0=u1 v1.0.0 f1; v2.0.0=u1 u2 v2.0.0 f1; main=github; HEAD=main'

# --- Side by side

# How many forks are synced at a time: 12 forks GitHub lists with a head each, though neither a
# fork nor a clone exists, so every sync is a clone that fails once the gate lets it go
gh_forks=(w{01..12})
for n in $gh_forks; do
  gh_pinned[$n]=$n$'\nmain\n'${(l:40::1:):-}$'\nup/'$n$'\n\n\nmain\n'${(l:40::2:):-}
  want_line[wide/$n]="failed, fatal: '$root/remote/hareki/$n.git' does not appear to be a git repository"
done

# run_wide <run> <forks at a time> <sync-forks args>: the run, held at the gate
run_wide() {
  rm -rf $root/held $root/opening $root/open $root/in-flight
  mkdir $root/held
  local -i width=$2
  run_sync $1 "${@[3,-1]}"
}

run_wide default 10
t_eq 'without -j, 10 forks are synced at a time' "$(<$root/in-flight)" 10
t_eq 'side by side: exit status' $rc 1
t_unordered 'side by side: still a line per fork, and the tally' "$(plain $root/default.out)" "$(report wide)

==> 12 failed"

run_wide jobs 3 --jobs=3
t_eq 'with --jobs=3, 3 at a time' "$(<$root/in-flight)" 3

t_done
