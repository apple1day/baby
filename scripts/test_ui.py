#!/usr/bin/env python3
"""Run BabyUITests on a disposable iPhone using Xcode 16+ and the Python standard library."""
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import sys
import tempfile
import time
import uuid

ROOT = Path(__file__).resolve().parents[1]
SIMCTL = ["xcrun", "simctl"]
SERVICE_ERROR = re.compile(r"test runner hung before establishing connection|failed to bless service hub|"
                           r"DTServiceHubClient failed|failed to establish connection.*test runner", re.I)
CASE = re.compile(r"Test Case '-\[[^ ]+ (test\w+)\]' (started|passed|failed|skipped)(?: \(([\d.]+) seconds\))?")


def simulator_type(runtimes):
    version = os.environ.get("BABY_SIMULATOR_OS", "").strip()
    if version and not re.fullmatch(r"\d+(\.\d+){0,2}", version):
        raise ValueError("Expected BABY_SIMULATOR_OS like 26.2")
    choices = []
    for runtime in runtimes:
        if not runtime["isAvailable"] or ".iOS-" not in runtime["identifier"]:
            continue
        ios = runtime["version"]
        if version and not (ios + ".").startswith(version + "."):
            continue
        parts = tuple(map(int, ios.split(".")))
        if parts < (17,):
            continue
        for model in runtime["supportedDeviceTypes"]:
            name = model["name"]
            if name.startswith("iPhone ") and "Air" not in name:
                choices.append((parts, name in ("iPhone 17", "iPhone 16", "iPhone 15"),
                                name, model["identifier"], runtime["identifier"]))
    if not choices:
        raise RuntimeError(f"No compatible iPhone runtime for iOS {version or '17+'}")
    _, _, name, device, runtime = max(choices)
    print(f"Using {name} / {runtime}")
    return device, runtime


def stop(process):
    # Interrupt xcodebuild first so it has time to finish writing the result bundle.
    for sig, grace in [(signal.SIGINT, 45), (signal.SIGTERM, 10), (signal.SIGKILL, 5)]:
        if process.poll() is not None:
            break
        try:
            os.killpg(process.pid, sig)
            process.wait(timeout=grace)
        except (ProcessLookupError, subprocess.TimeoutExpired):
            pass


def run(command, log, timeout, *, testing=False):
    print(f"--- {log.stem} (limit {timeout}s) ---", flush=True)
    start = time.monotonic()
    with log.open("wb") as output, log.open(errors="replace") as reader:
        process = subprocess.Popen(command, cwd=ROOT, stdout=output, stderr=subprocess.STDOUT,
                                   start_new_session=True, env=dict(os.environ, NSUnbufferedIO="YES"))
        try:
            while process.poll() is None:
                chunk = reader.read()
                if testing:
                    print(chunk, end="", flush=True)
                elapsed = time.monotonic() - start
                if elapsed >= timeout:
                    raise RuntimeError(f"{log.stem} timed out after {timeout}s")
                if testing:
                    status = log.read_text(errors="replace")
                    error = SERVICE_ERROR.search(status)
                    if error:
                        raise RuntimeError(error.group())
                    if elapsed > 420 and not CASE.search(status):
                        raise RuntimeError("No XCTest case started within 420s")
                time.sleep(1)
        finally:
            stop(process)
            print(reader.read() if testing else log.read_text(errors="replace")[-1200:])
            print(f"--- {log.stem}: {time.monotonic() - start:.1f}s, exit {process.returncode} ---")
    if process.returncode and not testing:
        raise RuntimeError(f"{log.stem} failed, see {log.name}")
    return process.returncode


def case_nodes(nodes):
    for node in nodes:
        if node["nodeType"] == "Test Case":
            yield node
        else:
            yield from case_nodes(node.get("children", []))


def report(out, code, error):
    log = out / "xcodebuild.log"
    text = log.read_text(errors="replace") if log.exists() else ""
    expected = {name for path in (ROOT / "BabyUITests").rglob("*.swift")
                for name in re.findall(r"^\s*func (test\w+)\(", path.read_text(), re.M)}
    rows = {name: ("Not run", "-") for name in sorted(expected)}
    for name, state, duration in CASE.findall(text):
        # A later successful retry cannot hide a failure or a skip.
        if rows.get(name, (None,))[0] not in ("Failed", "Skipped"):
            rows[name] = ("Incomplete" if state == "started" else state.title(), duration + "s" if duration else "-")
    bundle = out / "BabyUITests.xcresult"
    complete = False
    if log.exists():
        try:
            for _ in range(15):
                if (bundle / "Info.plist").is_file():
                    break
                time.sleep(1)
            else:
                raise RuntimeError("Incomplete xcresult: missing Info.plist")
            tool = ["xcrun", "xcresulttool"]
            path = ["--path", str(bundle)]
            tests = out / "tests.json"
            with tests.open("w") as fp:
                subprocess.run(tool + ["get", "test-results", "tests"] + path, stdout=fp, check=True, timeout=60)
            cases = list(case_nodes(json.loads(tests.read_text())["testNodes"]))
            complete = bool(expected) and len(cases) == len(expected)
            seen = set()
            for node in cases:
                name = (node.get("nodeIdentifier") or node["name"]).split("(")[0].split("/")[-1].split(".")[-1]
                seen.add(name)
                state = node.get("result", "Unknown")
                previous, duration = rows.get(name, (None, "-"))
                if previous == "Failed" or (previous == "Skipped" and state == "Passed"):
                    state = previous
                rows[name] = (state, node.get("duration") or duration)
                complete &= state == "Passed"
            complete &= seen == expected
            try:
                run(tool + ["export", "attachments"] + path + ["--output-path", str(out / "attachments")],
                    out / "export.log", 90)
            except (OSError, RuntimeError) as exc:
                print(f"::warning::Attachment export: {exc}")
        except (OSError, RuntimeError, ValueError, KeyError, TypeError, AttributeError, subprocess.SubprocessError) as exc:
            error = f"{error or ''} {exc}".strip()
    if SERVICE_ERROR.search(text):
        error = error or "XCTest service unavailable"
    failed = any(state == "Failed" for state, _ in rows.values())
    if error:
        result, status = "Environment / incomplete results", 2
    elif failed:
        result, status = ("Assertion failure" if "XCTAssert" in text else "Test failure"), 1
    elif code is None or (code and not CASE.search(text)):
        result, status = "Environment / runner did not start", 2
    elif code != 0 or not complete or not all(state == "Passed" for state, _ in rows.values()):
        result, status = "Incomplete or skipped tests" if not complete else "xcodebuild failed", 3
    else:
        result, status = "Passed", 0
    lines = [f"## Baby UI — {result}", "", f"xcodebuild: {code if code is not None else 'no exit status'}",
             error or "", "", "| Test | Result | Duration |", "|---|---|---|"]
    for name, (state, duration) in rows.items():
        if state == "Failed" and re.search(rf"{name}\].*XCTAssert", text):
            state = "Assertion failed"
        lines.append(f"| {name} | {state} | {duration} |")
    summary = "\n".join(lines) + "\n"
    print(summary)
    (out / "summary.md").write_text(summary)
    return status


def main():
    build = ROOT / "build"
    build.mkdir(exist_ok=True)
    out = Path(tempfile.mkdtemp(dir=build, prefix="ui-"))
    print(f"Results: {out}")
    udid = code = error = None
    try:
        runtimes = json.loads(subprocess.check_output(SIMCTL + ["list", "runtimes", "-j"], timeout=90))
        device, runtime = simulator_type(runtimes["runtimes"])
        created = subprocess.check_output(SIMCTL + ["create", f"Baby-{out.name}", device, runtime],
                                          text=True, timeout=90)
        udid = str(uuid.UUID(created.strip())).upper()
        print(f"Disposable simulator: {udid}")
        with tempfile.TemporaryDirectory(prefix="BabyDerivedData-") as derived:
            destination = ["-destination", f"platform=iOS Simulator,id={udid}"]
            run(["xcodebuild", "-project", "Baby.xcodeproj", "-scheme", "Baby", "-configuration", "Debug",
                 *destination, "-derivedDataPath", derived, "build-for-testing"], out / "build.log", 600)
            products = Path(derived) / "Build/Products"
            plans = list(products.glob("*.xctestrun"))
            if len(plans) != 1:
                raise RuntimeError(f"Expected one .xctestrun, found {len(plans)}")
            # Finish compilation before the memory-intensive first boot. The first
            # XCTest case, not an app inventory, confirms the runner is connected.
            boot = out / "boot.log"
            run(SIMCTL + ["bootstatus", udid, "-b"], boot, 420)
            status = boot.read_text(errors="replace")
            if re.search(r"data\s+migration\s+failed", status, re.I):
                raise RuntimeError("Simulator data migration failed")
            if "isTerminal=NO" in status and "isTerminal=YES" not in status:
                raise RuntimeError("Simulator did not finish booting")
            code = run(["xcodebuild", "test-without-building", "-xctestrun", str(plans[0]), *destination,
                        "-resultBundlePath", str(out / "BabyUITests.xcresult"), "-parallel-testing-enabled", "NO",
                        "-test-timeouts-enabled", "YES", "-default-test-execution-time-allowance", "180",
                        "-maximum-test-execution-time-allowance", "180"], out / "xcodebuild.log", 1320, testing=True)
    except (OSError, RuntimeError, ValueError, KeyError, subprocess.SubprocessError) as exc:
        error = str(exc)
        print(f"::error::{error}")
    finally:
        if udid:
            for action in ("shutdown", "delete"):
                try:
                    subprocess.run(SIMCTL + [action, udid], check=True, timeout=30)
                except (OSError, subprocess.SubprocessError) as exc:
                    print(f"::warning::simctl {action} {udid}: {exc}")
    return report(out, code, error)


if __name__ == "__main__":
    if sys.platform != "darwin" or len(sys.argv) != 1:
        sys.exit("Run python3 scripts/test_ui.py on a Mac with Xcode. No existing simulator ID is accepted.")
    sys.exit(main())
