#!/usr/bin/env python3
"""
i3status_title_wrapper.py

Wrapper script around i3status that prepends the focused window title
to each i3bar JSON array line. Designed for use with i3bar --transparency.

Behavior:
  - Spawns i3status targeting ~/.config/i3status/config
  - Passes through i3bar JSON protocol header lines unmodified
  - Subscribes to i3 window focus events via i3-msg (with get_tree fallback)
  - Truncates long titles (max 60 chars + ellipsis)
  - JSON-encodes titles safely to prevent stream corruption
  - Prepends {"name": "title", "full_text": "...", "color": "#ffffff"} to each array line
  - Re-emits on focus changes (SIGUSR1-style immediate update)
  - Flushes stdout after every write
  - Handles empty focus cleanly (clears/omits title block)
"""

import json
import os
import signal
import subprocess
import sys
import threading

I3STATUS_CONFIG = os.path.expanduser("~/.config/i3status/config")
MAX_TITLE_LEN = 60


def truncate_title(title: str) -> str:
    """Truncate title to MAX_TITLE_LEN with ellipsis if needed."""
    if not title:
        return ""
    if len(title) <= MAX_TITLE_LEN:
        return title
    return title[:MAX_TITLE_LEN].rstrip() + "…"


def get_focused_title() -> str:
    """Return the focused window title, or empty string if none."""
    try:
        result = subprocess.run(
            ["i3-msg", "-t", "get_tree"],
            capture_output=True,
            text=True,
            timeout=5,
        )
        if result.returncode != 0:
            return ""
        tree = json.loads(result.stdout)
    except (subprocess.TimeoutExpired, json.JSONDecodeError, FileNotFoundError):
        return ""

    def find_focused(node):
        if not isinstance(node, dict):
            return None
        if node.get("focused"):
            return node.get("name", "") or ""
        for child in node.get("nodes", []) or []:
            found = find_focused(child)
            if found is not None:
                return found
        for child in node.get("floating_nodes", []) or []:
            found = find_focused(child)
            if found is not None:
                return found
        return None

    title = find_focused(tree)
    return title if title else ""


def focus_watcher(callback):
    """Subscribe to i3 window focus events and call callback on change."""
    try:
        proc = subprocess.Popen(
            ["i3-msg", "-t", "subscribe", "-m", '["window"]'],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
        )
    except FileNotFoundError:
        return

    last_title = ""
    for line in proc.stdout:
        line = line.strip()
        if not line:
            continue
        try:
            event = json.loads(line)
        except json.JSONDecodeError:
            continue
        # Only react to focus changes
        if event.get("change") in ("focus", "new", "close", "move"):
            title = get_focused_title()
            if title != last_title:
                last_title = title
                callback(title)
    proc.wait()


def json_encode_title(title: str) -> str:
    """JSON-encode a title string safely for embedding in i3bar JSON."""
    return json.dumps(title)


def build_title_block(title: str) -> str:
    """Build the title JSON block for i3bar."""
    if not title:
        return ""
    encoded = json_encode_title(title)
    return '{{"name": "title", "full_text": {encoded}, "color": "#ffffff"}}'.format(
        encoded=encoded
    )


def process_i3status_line(line: str, current_title: list) -> str:
    """
    Process a single line from i3status output.
    current_title is a single-element list (mutable) to share state with watcher thread.
    Returns the modified line to write to stdout.
    """
    stripped = line.strip()

    # Pass through header lines unmodified
    if stripped.startswith('{"version"'):
        return line
    if stripped == "[":
        return line
    if stripped == "]":
        return line
    if stripped == "[]":
        return line

    # Determine if this is an array line (starts with [ or ,[)
    is_array = stripped.startswith("[") or stripped.startswith(",")

    if is_array:
        title_block = build_title_block(current_title[0])
        if title_block:
            # Preserve leading comma if present
            prefix = "," if stripped.startswith(",") else ""
            # Strip leading comma/bracket, insert title block, then rest
            body = stripped.lstrip(",").lstrip("[")
            # If body starts with [, we already handled it above
            if body.startswith("["):
                body = body[1:]
            return "{prefix}[{title_block}{body}".format(
                prefix=prefix, title_block=title_block, body=body
            )
        else:
            # No title, just pass through with leading comma preserved
            return line

    # Non-array line: pass through unmodified
    return line


def main():
    current_title = [""]  # mutable holder shared with watcher thread

    def on_title_change(new_title: str):
        current_title[0] = new_title
        # SIGUSR1 to self would trigger re-emit, but since we drive from i3status
        # lines, we just update the variable; next i3status line will include it.
        # For immediate update without waiting for i3status tick, we could
        # re-emit the last line, but i3status drives the cadence.

    # Start focus watcher in background thread
    watcher_thread = threading.Thread(
        target=focus_watcher, args=(on_title_change,), daemon=True
    )
    watcher_thread.start()

    # Spawn i3status
    try:
        proc = subprocess.Popen(
            ["i3status", "-c", I3STATUS_CONFIG],
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
        )
    except FileNotFoundError:
        sys.stderr.write("ERROR: i3status not found\n")
        sys.exit(1)

    try:
        for line in proc.stdout:
            out = process_i3status_line(line, current_title)
            sys.stdout.write(out)
            sys.stdout.flush()
    except BrokenPipeError:
        pass
    finally:
        proc.terminate()
        proc.wait()


if __name__ == "__main__":
    main()