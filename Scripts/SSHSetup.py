import os
import platform
import shlex
import subprocess
import sys
from pathlib import Path


def ask_yes_no(prompt: str, default: bool = True) -> bool:
    hint = "[Y/n]" if default else "[y/N]"
    while True:
        try:
            reply = input(f"{prompt} {hint}: ").strip().lower()
        except (EOFError, KeyboardInterrupt):
            print("\nAborted.")
            sys.exit(1)

        if not reply:
            return default
        if reply in ("y", "yes"):
            return True
        if reply in ("n", "no"):
            return False
        print("Please enter 'yes' or 'no' (y/n).")


def ask_required(prompt: str) -> str:
    while True:
        try:
            value = input(f"{prompt}: ").strip()
        except (EOFError, KeyboardInterrupt):
            print("\nAborted.")
            sys.exit(1)

        if value:
            return value
        print("This field is required and cannot be empty.")


def run_command(cmd: list[str] | str, shell: bool = False) -> int:
    try:
        completed = subprocess.run(cmd, shell=shell, text=True)
        return completed.returncode
    except FileNotFoundError as exc:
        print(f"Command not found: {exc}")
        return 127
    except Exception as exc:
        print(f"Failed to run command: {exc}")
        return 1


def main() -> None:
    is_windows = platform.system().lower().startswith("win")
    home = Path.home()

    email = ask_required("Enter GitHub email")
    repo_name = ask_required("Enter repository name")

    explain = ask_yes_no(
        "Would you like to explain each step before running?",
        default=True,
    )

    key_dir = home / ".ssh" / "GitAuthentication" / repo_name
    key_path = key_dir / "id_rsa"
    pub_key_path = Path(f"{key_path}.pub")

    # Step 1: Create directory
    step1_desc = "Create a directory for the SSH key pair."
    step1_display = f"mkdir -p {key_dir}"

    def step1_action() -> int:
        key_dir.mkdir(parents=True, exist_ok=True)
        if not is_windows:
            os.chmod(home / ".ssh", 0o700)
            os.chmod(key_dir, 0o700)
        print(f"Directory ready: {key_dir}")
        return 0

    # Step 2: Generate RSA key pair
    step2_cmd = [
        "ssh-keygen",
        "-t",
        "rsa",
        "-b",
        "4096",
        "-C",
        email,
        "-f",
        str(key_path),
    ]
    step2_desc = "Generate a 4096-bit RSA SSH key pair."
    step2_display = " ".join(shlex.quote(part) for part in step2_cmd)

    # Step 3: Start ssh-agent and add key
    if is_windows:
        step3_desc = "Start the OpenSSH Authentication Agent service (Windows) and add the key."
        step3_display = (
            'powershell -Command "Start-Service ssh-agent -ErrorAction SilentlyContinue" '
            f'&& ssh-add "{key_path}"'
        )

        def step3_action() -> int:
            run_command(
                [
                    "powershell",
                    "-NoProfile",
                    "-Command",
                    "Set-Service -Name ssh-agent -StartupType Manual -ErrorAction SilentlyContinue; "
                    "Start-Service ssh-agent -ErrorAction SilentlyContinue",
                ]
            )
            return run_command(["ssh-add", str(key_path)])
    else:
        step3_desc = "Start ssh-agent in a subshell and add the private key."
        step3_display = f'eval "$(ssh-agent -s)" && ssh-add {shlex.quote(str(key_path))}'

        def step3_action() -> int:
            shell_cmd = (
                'eval "$(ssh-agent -s)" && '
                f"ssh-add {shlex.quote(str(key_path))} && "
                "echo 'Note: agent env vars apply to that subshell unless exported in your current shell.'"
            )
            return run_command(["sh", "-c", shell_cmd])

    # Step 4: Display public key
    step4_desc = "Display the public key so you can copy it to GitHub."
    step4_display = (
        f'type "{pub_key_path}"' if is_windows else f"cat {shlex.quote(str(pub_key_path))}"
    )

    def step4_action() -> int:
        if not pub_key_path.exists():
            print(f"Public key not found at: {pub_key_path}")
            return 1
        print(pub_key_path.read_text(encoding="utf-8").strip())
        return 0

    # Step 5: Manual GitHub instructions
    step5_desc = (
        "Add the public key to GitHub: "
        "GitHub > Settings > SSH and GPG keys > New SSH key > Paste the key > Save."
    )
    step5_display = "(manual browser step — no command)"

    def step5_action() -> int:
        print("Open https://github.com/settings/keys and add the public key printed above.")
        return 0

    # Step 6: Test SSH connection to GitHub
    step6_cmd = ["ssh", "-T", "git@github.com"]
    step6_desc = "Test SSH authentication against GitHub."
    step6_display = " ".join(step6_cmd)

    steps = [
        ("Step 1: Create Key Directory", step1_desc, step1_display, step1_action),
        (
            "Step 2: Generate SSH Key Pair",
            step2_desc,
            step2_display,
            lambda: run_command(step2_cmd),
        ),
        ("Step 3: Start SSH Agent & Add Key", step3_desc, step3_display, step3_action),
        ("Step 4: Show Public Key", step4_desc, step4_display, step4_action),
        ("Step 5: Add Key to GitHub", step5_desc, step5_display, step5_action),
        (
            "Step 6: Test GitHub Connection",
            step6_desc,
            step6_display,
            lambda: run_command(step6_cmd),
        ),
    ]

    for title, desc, cmd_text, action in steps:
        print(f"\n--- {title} ---")
        if explain:
            print(f"What it's about: {desc}")
        print(f"Command: {cmd_text}")

        if not ask_yes_no("Run this step?", default=True):
            print("Skipped.")
            continue

        code = action()
        if code != 0 and title != "Step 6: Test GitHub Connection":
            print(f"Step exited with code {code}.")
            if not ask_yes_no("Continue to next step anyway?", default=False):
                break


if __name__ == "__main__":
    main()
