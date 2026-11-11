"""Exports the Web build and publishes it to the public play page.

    python tools/publish_web.py ["optional commit message"]

1. Exports the "Web" preset (debug build, with the DBG menu) to ../build/web
2. Copies store/privacy.html next to it (the hosted privacy policy)
3. Commits and pushes ../build/web, which is a clone of the public
   github.com/a-k983/orbit-eats-play repo served by GitHub Pages at
   https://a-k983.github.io/orbit-eats-play/

Set GODOT to your Godot executable if it isn't at the default path.
"""
import os
import shutil
import subprocess
import sys

PROJECT = os.path.normpath(os.path.join(os.path.dirname(__file__), ".."))
WEB_DIR = os.path.normpath(os.path.join(PROJECT, "..", "build", "web"))
GODOT = os.environ.get("GODOT", r"D:\Godot\Godot_v4.7-stable_win64_console.exe")
PLAY_URL = "https://a-k983.github.io/orbit-eats-play/"


def run(cmd, cwd=None):
    print(">", " ".join(cmd), flush=True)
    subprocess.run(cmd, cwd=cwd, check=True)


def main():
    message = sys.argv[1] if len(sys.argv) > 1 else "Publish web build"
    if not os.path.isdir(os.path.join(WEB_DIR, ".git")):
        sys.exit(f"{WEB_DIR} isn't a git checkout of orbit-eats-play. Clone it there first:\n"
                 f"  git clone https://github.com/a-k983/orbit-eats-play.git \"{WEB_DIR}\"")
    run([GODOT, "--headless", "--path", PROJECT, "--export-debug", "Web", os.path.join(WEB_DIR, "index.html")])
    # The privacy policy page the game and store listings link to.
    shutil.copyfile(os.path.join(PROJECT, "store", "privacy.html"), os.path.join(WEB_DIR, "privacy.html"))
    run(["git", "add", "-A"], cwd=WEB_DIR)
    if subprocess.run(["git", "diff", "--cached", "--quiet"], cwd=WEB_DIR).returncode == 0:
        print("Nothing changed since the last publish.")
        return
    run(["git", "commit", "-q", "-m", message], cwd=WEB_DIR)
    run(["git", "push", "-q"], cwd=WEB_DIR)
    print(f"Published. GitHub Pages updates in about a minute: {PLAY_URL}")


if __name__ == "__main__":
    main()
