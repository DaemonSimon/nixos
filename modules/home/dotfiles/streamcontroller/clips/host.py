"""Runs the host's `clip` command (modules/home/clips.nix) from the sandbox.

StreamController is a Flatpak; `flatpak-spawn --host` (allowed by its
org.freedesktop.Flatpak permission) runs a command outside the sandbox.
The absolute path is used because the spawned command gets a bare PATH.

The spawned command would start in the app's working directory
(/app/bin/StreamController), which does not exist on the host, so the
portal refused to run it; --directory=/ avoids that.
"""

import subprocess

CLIP = "/etc/profiles/per-user/simon/bin/clip"


def run(*args: str, timeout: float = 40.0) -> tuple[bool, str]:
    try:
        done = subprocess.run(["flatpak-spawn", "--host", "--directory=/", CLIP, *args],
                              capture_output=True, text=True, timeout=timeout)
    except subprocess.TimeoutExpired:
        return False, "Zeitüberschr."
    except OSError as error:
        return False, str(error)
    return done.returncode == 0, (done.stdout or done.stderr).strip()


def running() -> bool:
    ok, out = run("status", timeout=5)
    return ok and out == "running"
