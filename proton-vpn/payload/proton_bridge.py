"""JSON-lines adapter for the official Proton VPN CLI."""
import codecs
import errno
import hashlib
import json
import os
import platform
import pty
import re
import select
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import tty
import urllib.request
from pathlib import Path

PACKAGE = "proton-vpn-cli"
ENV = dict(os.environ, NO_COLOR="1", TERM="dumb", COLUMNS="100", LC_ALL="C.UTF-8")
GUIDE = "https://protonvpn.com/support/linux-vpn-setup"
DEB_URL = (
    "https://repo.protonvpn.com/debian/dists/stable/main/binary-all/"
    "protonvpn-stable-release_1.0.10_all.deb"
)
DEB_SHA256 = "c8a9fffb4ebdd63db08ce7f11c9b0ac394064ae6a210feb9ab63a0f7d8d060a7"
AUTH_PROMPT = re.compile(
    r"(?:^|\n)(Password|2FA Token|Security key PIN|"
    r"No security key detected\. Insert your security key and press Enter): *$",
    re.I,
)


class VpnError(Exception):
    pass


def emit(**event):
    print(json.dumps(event), flush=True)


def command_error(output):
    lines = [line.strip() for line in output.splitlines() if line.strip()]
    if any("desktop app is currently running" in line for line in lines):
        return "Close the Proton VPN desktop app before using this popup."
    errors = [line for line in lines if line.startswith("Error:")]
    return "\n".join(errors or lines[-3:])[:700] or "Proton VPN command failed."


def connection_error(error):
    release = platform.release()
    modules = Path("/lib/modules")
    if modules.is_dir() and not (modules / release).is_dir():
        return VpnError(
            "VPN connection failed. Restart into the installed kernel to restore "
            f"the modules missing for Linux {release}."
        )
    return error


def cli(*args, timeout=75):
    result = subprocess.run(
        ["protonvpn", *args], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace",
        env=ENV, timeout=timeout, check=False,
    )
    if result.returncode or re.search(r"^Error:", result.stdout, re.M):
        raise VpnError(command_error(result.stdout))
    return result.stdout


def table_rows(output, header):
    """Find the tabulate header and skip the dashed divider and any footer."""
    lines = output.splitlines()
    for index, line in enumerate(lines[:-1]):
        if re.fullmatch(header, line.strip(), re.I):
            divider = lines[index + 1]
            columns = list(re.finditer(r"-+", divider))
            if not columns:
                break
            for row in lines[index + 2:]:
                if not row.strip():
                    break
                if len(columns) == 1:
                    yield row.strip(), ""
                else:
                    # tabulate can right-align numeric values within the last column.
                    split = columns[0].end()
                    yield row[:split].strip(), row[split:].strip()
            return
    raise VpnError("The CLI returned an unexpected table format. Check for a Proton VPN CLI update.")


def connection_status(output):
    fields = dict(
        (name.lower(), value.strip())
        for name, value in re.findall(r"^(Status|Server|Load|Protocol):\s*(.+)$", output, re.M)
    )
    if fields.get("status") not in {"Connected", "Disconnected"}:
        raise VpnError("The CLI did not report the VPN connection status.")
    return fields


def distro():
    info = platform.freedesktop_os_release()
    family = [info.get("ID", ""), *info.get("ID_LIKE", "").split()]
    if "arch" in family:
        manager = "pacman"
    elif "debian" in family or "ubuntu" in family:
        manager = "apt-get"
    elif "fedora" in family and re.fullmatch(r"[0-9]+", info.get("VERSION_ID", "")):
        manager = "dnf"
    else:
        manager = ""
    return manager, info


def package_step(*args):
    result = subprocess.run(
        ["/usr/bin/pkexec", "--disable-internal-agent", *args], stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, check=False,
    )
    if result.returncode == 126:
        raise VpnError("Package installation was canceled.")
    if result.returncode:
        if result.returncode == 127 and not result.stdout.strip():
            raise VpnError("Could not request administrator access. Start your desktop’s Polkit agent and retry.")
        raise VpnError(command_error(result.stdout))
    return result.stdout


def install():
    manager, info = distro()
    if not manager:
        raise VpnError("Automatic installation is unavailable for this distribution.")
    if not Path("/usr/bin/pkexec").is_file():
        raise VpnError("Package installation needs pkexec and a running Polkit agent.")
    if manager == "pacman":
        package_step("/usr/bin/pacman", "-S", "--needed", "--noconfirm", PACKAGE, "gnome-keyring", "networkmanager")
    elif manager == "apt-get":
        policy = subprocess.run(
            ["/usr/bin/apt-cache", "policy", PACKAGE], capture_output=True, text=True,
            check=True, env=ENV,
        ).stdout
        if not re.search(r"^\s*Candidate: (?!\(none\))\S+", policy, re.M):
            with tempfile.TemporaryDirectory(prefix="ambxst-proton-") as temporary:
                release = Path(temporary) / "protonvpn-stable-release.deb"
                with urllib.request.urlopen(DEB_URL, timeout=30) as reply:
                    data = reply.read(2_000_000)
                if hashlib.sha256(data).hexdigest() != DEB_SHA256:
                    raise VpnError("Proton’s Debian repository package did not match its published checksum.")
                release.write_bytes(data)
                package_step("/usr/bin/dpkg", "-i", str(release))
            package_step("/usr/bin/apt-get", "update")
        package_step("/usr/bin/apt-get", "install", "-y", PACKAGE, "gnome-keyring", "network-manager")
    else:
        version = info["VERSION_ID"]
        repo = (
            f"https://repo.protonvpn.com/fedora-{version}-stable/protonvpn-stable-release/"
            "protonvpn-stable-release-1.0.5-1.noarch.rpm"
        )
        if subprocess.run(["/usr/bin/rpm", "-q", "protonvpn-stable-release"],
                          stdout=subprocess.DEVNULL, check=False).returncode:
            package_step("/usr/bin/dnf", "install", "-y", repo)
        package_step("/usr/bin/dnf", "--refresh", "install", "-y", PACKAGE, "gnome-keyring", "NetworkManager")
    if not shutil.which("protonvpn"):
        raise VpnError("The package manager finished, but the protonvpn command is missing from Ambxst’s PATH.")


def write_secret(fd, value):
    if not isinstance(value, str) or any(char in value for char in "\r\n\0"):
        raise VpnError("The sign-in field contains an invalid line break.")
    os.write(fd, (value + "\n").encode("utf-8"))


def sign_in(request):
    username = request["username"]
    password = request.pop("password")
    args = ["protonvpn", "signin"]
    if request.get("totp"):
        args.append("--totp")
    args.extend(["--", username])

    # getpass reads from /dev/tty. A private PTY keeps credentials out of argv
    # and lets the unmodified CLI handle authenticator codes and security keys.
    pid, fd = pty.fork()
    if pid == 0:
        try:
            tty.setraw(0)
            os.execvpe(args[0], args, ENV)
        finally:
            os._exit(127)

    pending = ""
    transcript = ""
    decoder = codecs.getincrementaldecoder("utf-8")("replace")
    signed_in = ""
    deadline = time.monotonic() + 180
    try:
        while True:
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                raise VpnError("Proton VPN sign-in timed out.")
            ready, _, _ = select.select([fd, sys.stdin], [], [], remaining)
            if sys.stdin in ready:
                line = sys.stdin.readline()
                answer = json.loads(line) if line else {"cancel": True}
                if answer.get("cancel"):
                    raise VpnError("Sign-in canceled.")
                if not pending:
                    continue
                write_secret(fd, answer.get("answer", ""))
                pending = ""
            if fd not in ready:
                continue
            try:
                data = os.read(fd, 4096)
            except OSError as exc:
                if exc.errno != errno.EIO:
                    raise
                data = b""
            if not data:
                break
            transcript = (transcript + decoder.decode(data).replace("\r", ""))[-8192:]
            success = re.search(r"Successfully signed in as '([^\n]+)'", transcript)
            if success:
                signed_in = success[1]
            match = AUTH_PROMPT.search(transcript)
            if match:
                prompt = match[1].lower()
                invalid = "Invalid two-factor authentication code" in transcript
                transcript = ""
                if prompt == "password":
                    if password is None:
                        raise VpnError("The CLI asked for the password again. Retry sign-in.")
                    write_secret(fd, password)
                    password = None
                    continue
                pending = {"2fa token": "token", "security key pin": "pin"}.get(prompt, "insert")
                emit(prompt=pending, invalid=invalid)
            elif "Press the button on your security key." in transcript:
                emit(prompt="touch")
                transcript = ""
            elif "Waiting for security key..." in transcript:
                emit(prompt="key")
                transcript = ""
    finally:
        os.close(fd)
        finished, _ = os.waitpid(pid, os.WNOHANG)
        if not finished:
            try:
                os.kill(pid, signal.SIGHUP)
            except ProcessLookupError:
                pass
            os.waitpid(pid, 0)

    if not signed_in:
        message = command_error(transcript)
        if re.search(r"authentication|already signed in|security key|keyring|desktop app|network|pin",
                     message, re.I):
            raise VpnError(message)
        raise VpnError("Sign-in failed. Check the Proton VPN CLI and your desktop keyring.")
    return {"account": signed_in}


def dispatch(request):
    action = request["action"]
    if action == "probe":
        if not shutil.which("protonvpn"):
            manager, info = distro()
            return {"installed": False, "distro": info.get("PRETTY_NAME", "Linux"),
                    "canInstall": bool(manager), "guide": GUIDE}
        output = cli("info")
        match = re.search(r"^Account: '(.*)'$", output, re.M)
        if not match:
            raise VpnError("The CLI did not report a Proton VPN account.")
        return {"installed": True, "account": "" if match[1] == "None" else match[1]}
    if action == "install":
        install()
        return {}
    if action == "signin":
        return sign_in(request)
    if action == "status":
        return {"connection": connection_status(cli("status", timeout=8 if request.get("poll") else 75))}
    if action == "countries":
        rows = table_rows(cli("countries", "list"), r"Country\s+Code")
        countries = [{"name": name, "code": code} for name, code in rows
                     if name and re.fullmatch(r"[A-Z]{2}", code)]
        return {"countries": sorted(countries, key=lambda entry: entry["name"].casefold())}
    if action == "cities":
        rows = table_rows(cli("cities", "list", "--", request["country"]), r"City\s+Features")
        return {"cities": [{"name": name, "features": features} for name, features in rows if name]}
    if action == "settings":
        rows = table_rows(cli("config", "list"), r"Setting\s+Value")
        return {"settings": dict(rows)}
    if action in {"set", "setting-help"}:
        key = request["key"]
        if not re.fullmatch(r"[a-z0-9][a-z0-9-]*", key):
            raise VpnError("Invalid Proton VPN setting name.")
        args = ["config", "set", key]
        if action == "setting-help":
            return {"help": cli(*args, "--help").strip(), "setting": key}
        value = request["value"]
        if key == "custom-dns" and value == "on":
            args += ["--dns=" + request["dns"]]
        return {"notice": cli(*args, "--", value).strip()}
    if action == "connect":
        args = ["connect"]
        for key in ("country", "city"):
            if request.get(key):
                args.append(f"--{key}={request[key]}")
        for flag in request.get("flags", []):
            if flag not in {"p2p", "securecore", "tor", "random"}:
                raise VpnError("Invalid Proton VPN server filter.")
            args.append("--" + flag)
        if request.get("server"):
            args += ["--", request["server"]]
        try:
            return {"notice": cli(*args, timeout=120).strip()}
        except (VpnError, subprocess.TimeoutExpired) as exc:
            hint = connection_error(exc)
            if hint is exc:
                raise
            raise hint from exc
    if action in {"disconnect", "signout"}:
        return {"notice": cli(action).strip()}
    raise VpnError("Unknown Proton VPN action.")


if __name__ == "__main__":
    try:
        emit(result=dispatch(json.loads(sys.stdin.readline())))
    except VpnError as exc:
        emit(error=str(exc))
    except subprocess.TimeoutExpired:
        emit(error="The Proton VPN command timed out. Try again.")
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError):
        emit(error="Could not complete the Proton VPN request. Check the CLI and try again.")
