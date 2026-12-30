#!/usr/bin/env python3
# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
"""
Run test scenes made with tools/scene_test.gd.

By default, run each test headless, as fast as it can, and print its TEST
lines and any script errors. A test fails if it exits with an error, which
happens when a check fails or it times out, or if it has script errors. Exit
with code 1 if any test failed.

With --window, play a single test in a window instead, with the pauses after
each step, like Run Current Scene in the editor. The test stays open at the
end until the window is closed. Press Escape in the window to quit at any
moment.

With --record, play a single test in a window and record it with Godot's
Movie Maker mode, to the file in the project setting
editor/movie_writer/movie_file. The test quits by itself at the end, which
ends the recording.

The tests are given as .tscn files, or as directories in which every
*_test.tscn file is run. Arguments after -- are passed to Godot, for example
-- --debug-collisions to show the collision shapes.

The Godot command is taken from --godot, or from the GODOT environment
variable, or is "godot". It can have arguments, for example:
GODOT="flatpak run --command=godot org.godotengine.Godot".
"""

import argparse
import os
import re
import shlex
import signal
import subprocess
import sys
from pathlib import Path

PROJECT_DIR = Path(__file__).resolve().parent.parent
TEST_SCENE_SUFFIX = "_test.tscn"

# Godot stops a test that takes too long by itself, see headless_timeout and
# recording_timeout in scene_test.gd. This is a margin in case Godot hangs.
PROCESS_TIMEOUT_SECONDS = 600

# Lines of the output that are shown for headless runs.
REPORTED_LINE = re.compile(r"TEST |SCRIPT ERROR|Parse Error")
SCRIPT_ERROR_LINE = re.compile(r"SCRIPT ERROR|Parse Error")
MOVIE_FILE_SETTING = re.compile(r'^movie_writer/movie_file="(.*)"$', re.MULTILINE)


def find_scenes(paths: list[str]) -> list[Path]:
    scenes: list[Path] = []
    for path_text in paths:
        path = Path(path_text)
        if not path.is_absolute():
            path = Path.cwd() / path
        if path.is_dir():
            scenes.extend(sorted(path.glob("*" + TEST_SCENE_SUFFIX)))
        elif path.suffix == ".tscn" and path.is_file():
            scenes.append(path)
        else:
            sys.exit(f"Not a test scene or a directory: {path_text}")
    if not scenes:
        sys.exit("No test scenes found.")
    return scenes


def resource_path(scene: Path) -> str:
    try:
        relative = scene.resolve().relative_to(PROJECT_DIR)
    except ValueError:
        sys.exit(f"The test scene is not inside the project: {scene}")
    return "res://" + relative.as_posix()


def movie_file() -> str:
    project_settings = (PROJECT_DIR / "project.godot").read_text(encoding="utf-8")
    match = MOVIE_FILE_SETTING.search(project_settings)
    if not match:
        sys.exit("The project has no movie_writer/movie_file setting to record to.")
    return match.group(1)


def run_godot(
    command: list[str], capture: bool = False, timeout: float | None = None
) -> subprocess.CompletedProcess[str]:
    """Run Godot in a process group of its own, and stop the whole group if this is interrupted
    with Ctrl+C or times out.

    Stopping only the process that was started isn't enough: with Flatpak, Godot runs in a
    sandbox whose processes don't end with the first one.
    """
    pipe = subprocess.PIPE if capture else None
    process = subprocess.Popen(command, stdout=pipe, stderr=pipe, text=True, process_group=0)
    try:
        stdout, stderr = process.communicate(timeout=timeout)
    except (KeyboardInterrupt, subprocess.TimeoutExpired):
        os.killpg(process.pid, signal.SIGTERM)
        process.wait()
        raise
    return subprocess.CompletedProcess(command, process.returncode, stdout, stderr)


def run_headless(godot: list[str], scenes: list[Path], godot_args: list[str]) -> int:
    failed: list[str] = []
    for scene in scenes:
        scene_path = resource_path(scene)
        print("==", scene_path, flush=True)
        command = [*godot, "--headless", "--path", str(PROJECT_DIR), *godot_args, scene_path]
        try:
            result = run_godot(command, capture=True, timeout=PROCESS_TIMEOUT_SECONDS)
        except subprocess.TimeoutExpired:
            print(f"Godot didn't quit after {PROCESS_TIMEOUT_SECONDS} seconds.")
            failed.append(scene_path)
            continue
        script_errors = 0
        for line in (result.stdout + result.stderr).splitlines():
            if REPORTED_LINE.search(line):
                print(line)
            if SCRIPT_ERROR_LINE.search(line):
                script_errors += 1
        # A script error stops the function where it happens, but the test can still end
        # normally, so it counts as a failure too.
        if result.returncode != 0 or script_errors:
            print(f"exit code {result.returncode}, script errors {script_errors}")
            failed.append(scene_path)
    print("failed:", ", ".join(failed) if failed else "none")
    return 1 if failed else 0


def run_in_window(
    godot: list[str], scene: Path, godot_args: list[str], record: bool
) -> int:
    command = [*godot, "--path", str(PROJECT_DIR), *godot_args]
    recording = ""
    if record:
        recording = movie_file()
        command += ["--write-movie", recording]
    command.append(resource_path(scene))
    try:
        returncode = run_godot(command).returncode
    except KeyboardInterrupt:
        return 130
    if recording:
        print(f"Recorded to {recording}")
    return returncode


def main() -> int:
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("tests", nargs="+", help="test scenes, or directories with test scenes")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--window", action="store_true", help="play a single test in a window")
    mode.add_argument(
        "--record", action="store_true", help="play a single test in a window and record it"
    )
    parser.add_argument(
        "--godot",
        default=os.environ.get("GODOT", "godot"),
        help="the Godot command (default: $GODOT or godot)",
    )

    arguments = sys.argv[1:]
    godot_args: list[str] = []
    if "--" in arguments:
        separator = arguments.index("--")
        arguments, godot_args = arguments[:separator], arguments[separator + 1 :]
    args = parser.parse_args(arguments)

    godot = shlex.split(args.godot)
    scenes = find_scenes(args.tests)
    if args.window or args.record:
        if len(scenes) != 1:
            sys.exit("--window and --record play a single test scene.")
        return run_in_window(godot, scenes[0], godot_args, args.record)
    return run_headless(godot, scenes, godot_args)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        sys.exit(130)
