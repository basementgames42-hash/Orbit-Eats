"""Mirrors Orbit Eats to the shared Basement Games GitHub account.

    python tools/publish_basement.py

Run it after committing (and after tools/publish_web.py when the web build
changed). It updates github.com/basementgames42-hash/Orbit-Eats:

1. Branch "Alon" (the source): every new commit on local "main" since the
   last sync is copied onto local "Alon" with the same files, message and
   dates, then pushed. Author emails that aren't GitHub no-reply addresses
   are replaced with one, so no personal email lands in the public repo.
2. Branch "gh-pages" (the web build, served at PLAY_URL): ../build/web is
   copied into ../build/basement-pages (a clone of that branch), committed
   and pushed if anything changed.

Pushes use the Basement Games login stored in the GitHub CLI
(`gh auth login`, account basementgames42-hash); your active gh account
doesn't change. The last synced main commit is kept in refs/basement/synced.
"""
import os
import shutil
import subprocess
import sys

PROJECT = os.path.normpath(os.path.join(os.path.dirname(__file__), ".."))
ROOT = os.path.normpath(os.path.join(PROJECT, ".."))
WEB_DIR = os.path.join(ROOT, "build", "web")
PAGES_DIR = os.path.join(ROOT, "build", "basement-pages")
ACCOUNT = "basementgames42-hash"
REPO_URL = f"https://github.com/{ACCOUNT}/Orbit-Eats.git"
PLAY_URL = f"https://{ACCOUNT}.github.io/Orbit-Eats/"
BRANCH = "Alon"
SYNC_REF = "refs/basement/synced"
NOREPLY = "a-k983@users.noreply.github.com"
# Files on gh-pages that aren't part of the export.
PAGES_KEEP = {".git", ".nojekyll", "README.md"}


def git(*args, cwd=ROOT, env=None, stdin=None, check=True):
    r = subprocess.run(["git", *args], cwd=cwd, env=env, input=stdin, capture_output=True,
                       text=True, encoding="utf-8")
    if check and r.returncode != 0:
        sys.exit(f"git {' '.join(args)} failed:\n{r.stderr.strip()}")
    return r.stdout.strip()


def token() -> str:
    r = subprocess.run(["gh", "auth", "token", "--user", ACCOUNT], capture_output=True, text=True)
    if r.returncode != 0 or not r.stdout.strip():
        sys.exit(f"The GitHub CLI isn't signed in as {ACCOUNT}. Sign in once with:\n"
                 f"  gh auth login --web    (then `gh auth switch -u a-k983` to switch back)")
    return r.stdout.strip()


def push(refspec: str, cwd: str, tok: str) -> None:
    # The token goes to git through the environment, not the command line.
    env = dict(os.environ, BASEMENT_TOKEN=tok)
    helper = '!f() { echo username=x-access-token; echo "password=$BASEMENT_TOKEN"; }; f'
    print(f"> git push {REPO_URL} {refspec}", flush=True)
    git("-c", "credential.helper=", "-c", f"credential.helper={helper}",
        "push", "-q", REPO_URL, refspec, cwd=cwd, env=env)


def safe_email(email: str) -> str:
    return email if email.endswith("@users.noreply.github.com") else NOREPLY


def sync_source(tok: str) -> None:
    last = git("rev-parse", "-q", "--verify", SYNC_REF, check=False)
    if not last or not git("rev-parse", "-q", "--verify", f"refs/heads/{BRANCH}", check=False):
        sys.exit(f"Missing {SYNC_REF} or the {BRANCH} branch; see the Basement Games section in BUILDING.md.")
    tip = git("rev-parse", f"refs/heads/{BRANCH}")
    commits = git("rev-list", "--reverse", "--first-parent", f"{last}..main").split()
    for c in commits:
        an, ae, ad, cn, ce, cd, msg = git("log", "-1", "--format=%an%x00%ae%x00%aI%x00%cn%x00%ce%x00%cI%x00%B", c).split("\x00", 6)
        env = dict(os.environ, GIT_AUTHOR_NAME=an, GIT_AUTHOR_EMAIL=safe_email(ae), GIT_AUTHOR_DATE=ad,
                   GIT_COMMITTER_NAME=cn, GIT_COMMITTER_EMAIL=safe_email(ce), GIT_COMMITTER_DATE=cd)
        tip = git("commit-tree", f"{c}^{{tree}}", "-p", tip, "-F", "-", env=env, stdin=msg)
        print(f"  {BRANCH} <- {msg.splitlines()[0] if msg else c[:7]}")
    if commits:
        git("update-ref", f"refs/heads/{BRANCH}", tip)
        git("update-ref", SYNC_REF, commits[-1])
    if git("diff", "--name-only", "main", BRANCH):
        sys.exit(f"{BRANCH} doesn't match main after syncing; not pushing.")
    push(f"refs/heads/{BRANCH}:refs/heads/{BRANCH}", ROOT, tok)
    print(f"Source: {len(commits)} new commit(s) on {BRANCH}.")


def sync_pages(tok: str) -> None:
    if not os.path.isfile(os.path.join(WEB_DIR, "index.html")):
        print(f"No web build in {WEB_DIR}; skipping the play page.")
        return
    if not os.path.isdir(os.path.join(PAGES_DIR, ".git")):
        git("clone", "-q", "--branch", "gh-pages", "--single-branch", REPO_URL, PAGES_DIR)
    git("pull", "-q", "--ff-only", cwd=PAGES_DIR)
    for name in os.listdir(PAGES_DIR):
        if name not in PAGES_KEEP:
            path = os.path.join(PAGES_DIR, name)
            shutil.rmtree(path) if os.path.isdir(path) else os.remove(path)
    for name in os.listdir(WEB_DIR):
        if name not in PAGES_KEEP:
            src = os.path.join(WEB_DIR, name)
            if os.path.isdir(src):
                shutil.copytree(src, os.path.join(PAGES_DIR, name))
            else:
                shutil.copy2(src, PAGES_DIR)
    git("add", "-A", cwd=PAGES_DIR)
    if not git("status", "--porcelain", cwd=PAGES_DIR):
        print("Play page: already up to date.")
        return
    msg = "Web build: " + git("log", "-1", "--format=%s", "main")
    git("-c", "user.name=a-k983", "-c", f"user.email={NOREPLY}", "commit", "-q", "-m", msg, cwd=PAGES_DIR)
    push("HEAD:refs/heads/gh-pages", PAGES_DIR, tok)
    print(f"Play page updated; GitHub Pages refreshes in about a minute: {PLAY_URL}")


def main() -> None:
    tok = token()
    sync_source(tok)
    sync_pages(tok)


if __name__ == "__main__":
    main()
