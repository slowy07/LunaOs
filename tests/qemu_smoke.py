#!/usr/bin/env python3
"""Boot LunaOs test-kernel copies in QEMU and verify serial selftest markers."""

import argparse
import re
import shutil
import subprocess
import sys
import tempfile
import time
from dataclasses import dataclass
from pathlib import Path

EXPECTED_CASES: tuple[str, ...] = (
    "memory_alloc_release",
    "heap_alloc_free",
    "page_reserve_release",
    "page_map_purge",
    "page_user_validate",
    "vfs_file_roundtrip",
    "ipc_order_ownership_expiry",
    "stream_circular_fifo",
    "task_service_state",
    "rtc_tick_sleep",
    "dma_guard_selftest",
    "sb16_optional_state",
    "storage_device_state",
    "network_stack_state",
    "gdt_idt_descriptors",
    "real_mode_boot",
    "protected_mode_boot",
    "long_mode_state",
    "compatibility_mode_execution",
    "vfs_builtin_files",
    "ps2_keyboard_ring_fifo",
    "pci_enumeration_state",
)

EXPECTED_BOOT_CHECKS: tuple[str, ...] = (
    "core fundamental",
    "dma",
    "stream",
    "acpi",
    "page",
    "library",
    "gdt",
    "idt",
    "rtc",
    "ps2",
    "sb16",
    "ipc",
    "vfs",
    "storage",
    "network",
    "task",
    "services",
    "smp",
)

BOOT_CHECK_PATTERN = re.compile(
    r"^(?P<name>.+) \.\.\.\. \[(?P<status>pass|fail)\]$"
)
BOOT_PROMPT = "press any to continue"
BOOT_FAIL_REASON = "  reason: simulated SB16 DMA selftest failure; audio disabled."
# QEMU before 11.2 maps unsigned 8-bit 0x80 to a constant ~255 sample DC
# offset, while the old square-wave selftest peaked near +-16384.
SILENCE_PEAK_LIMIT = 512

PANIC_PATTERNS: tuple[str, ...] = (
    "Error:",
    "KERNEL PANIC",
    "kernel debug dump",
)

DONE_PATTERN = re.compile(r"LUNA_TEST_DONE passed=(\d+) failed=(\d+)")
PANIC_REPORT_PATTERN = re.compile(
    r"\*\*\* KERNEL PANIC \*\*\*\n"
    r"message: Error: page fault\.\n"
    r"rax=[0-9A-F]{16} rbx=[0-9A-F]{16} rcx=[0-9A-F]{16} rdx=[0-9A-F]{16}\n"
    r"rsi=[0-9A-F]{16} rdi=[0-9A-F]{16} rbp=[0-9A-F]{16} rsp=[0-9A-F]{16}\n"
    r"r8 =[0-9A-F]{16} r9 =[0-9A-F]{16} r10=[0-9A-F]{16} r11=[0-9A-F]{16}\n"
    r"r12=[0-9A-F]{16} r13=[0-9A-F]{16} r14=[0-9A-F]{16} r15=[0-9A-F]{16}\n"
    r"rip=[0-9A-F]{16} rflags=[0-9A-F]{16}\n"
    r"stack: (?:[0-9A-F]{16} ){7}[0-9A-F]{16}\n"
    r"system halted\n"
)


@dataclass(frozen=True)
class Variant:
    name: str
    memory_mib: int
    sb16: bool
    nic: bool
    cpus: int = 1


VARIANTS: tuple[Variant, ...] = (
    Variant("sb16_net_16m", 16, True, True),
    Variant("no_sb16_no_net_16m", 16, False, False),
    Variant("sb16_no_net_32m", 32, True, False),
    Variant("smp_2cpu_16m", 16, True, True, 2),
)


def build_command(
    variant: Variant,
    disk: Path,
    serial_log: Path,
    monitor: bool = False,
    audio_log: Path | None = None,
) -> list[str]:
    cmd = [
        "qemu-system-x86_64",
        "-display", "none",
        "-monitor", "stdio" if monitor else "none",
        "-no-reboot",
        "-m", str(variant.memory_mib),
        "-smp", str(variant.cpus),
        "-rtc", "base=localtime",
        "-drive", f"file={disk},media=disk,format=raw",
        "-serial", f"file:{serial_log}",
    ]
    if variant.sb16:
        if audio_log is not None:
            cmd += [
                "-audiodev", f"wav,id=aud0,path={audio_log}",
                "-device", "sb16,audiodev=aud0",
            ]
        else:
            cmd += ["-device", "sb16"]
    if variant.nic:
        cmd += ["-nic", "user,model=e1000"]
    else:
        cmd += ["-nic", "none"]
    return cmd


def parse_log(
    text: str,
) -> tuple[int, list[str], list[tuple[str, str]], list[tuple[int, int]]]:
    begin = 0
    done = []
    passed = []
    failed = []
    for raw in text.splitlines():
        line = raw.strip("\r")
        if line == "LUNA_TEST_BEGIN":
            begin += 1
        elif line.startswith("LUNA_TEST_PASS "):
            passed.append(line[len("LUNA_TEST_PASS "):].strip())
        elif line.startswith("LUNA_TEST_FAIL "):
            rest = line[len("LUNA_TEST_FAIL "):].strip()
            name, sep, detail = rest.partition(" code=")
            failed.append((name, detail if sep else ""))
        elif line.startswith("LUNA_TEST_DONE "):
            match = DONE_PATTERN.fullmatch(line)
            if match:
                done.append((int(match.group(1)), int(match.group(2))))
            else:
                failed.append(("<malformed DONE>", line))
    return begin, passed, failed, done


def normalize_serial(text: str) -> str:
    return text.replace("\r\n", "\n").replace("\r", "")


def parse_boot_checks(text: str) -> list[tuple[str, str]]:
    checks: list[tuple[str, str]] = []
    for line in normalize_serial(text).splitlines():
        match = BOOT_CHECK_PATTERN.fullmatch(line)
        if match:
            checks.append((match.group("name"), match.group("status")))
    return checks


def validate_boot_checks(text: str, expected_fail: str | None = None) -> list[str]:
    normalized = normalize_serial(text)
    expected = [
        (name, "fail" if name == expected_fail else "pass")
        for name in EXPECTED_BOOT_CHECKS
    ]
    checks = parse_boot_checks(text)
    errors = []
    if checks != expected:
        errors.append(f"unexpected boot checks: {checks}")
    if expected_fail is None:
        if BOOT_PROMPT in normalized:
            errors.append("unexpected boot failure prompt")
    else:
        prompt_count = normalized.count(BOOT_PROMPT)
        if prompt_count != 1:
            errors.append(f"expected one boot failure prompt, got {prompt_count}")
        if BOOT_FAIL_REASON not in normalized:
            errors.append("missing verbose boot failure reason")
    return errors


def validate_selftests(text: str) -> list[str]:
    errors = []
    for pattern in PANIC_PATTERNS:
        if pattern in text:
            errors.append(f"forbidden panic output found: {pattern!r}")

    begin, passed, failed, done = parse_log(text)
    if begin != 1:
        errors.append(f"expected one LUNA_TEST_BEGIN, got {begin}")
    if failed:
        errors.append(f"reported failures: {failed}")
    if done != [(len(EXPECTED_CASES), 0)]:
        errors.append(f"unexpected DONE markers: {done}")
    if len(passed) != len(set(passed)):
        errors.append(f"duplicate passed markers: {passed}")
    missing = [name for name in EXPECTED_CASES if name not in passed]
    if missing:
        errors.append(f"missing passed markers: {missing}")
    unexpected = [name for name in passed if name not in EXPECTED_CASES]
    if unexpected:
        errors.append(f"unexpected passed markers: {unexpected}")
    return errors


def validate_variant(text: str) -> list[str]:
    return validate_boot_checks(text) + validate_selftests(text)


def validate_prompt(text: str, before_key: str) -> list[str]:
    errors = validate_boot_checks(text, expected_fail="sb16") + validate_selftests(text)
    normalized_before = normalize_serial(before_key)
    if BOOT_PROMPT not in normalized_before:
        errors.append("boot failure prompt did not appear before keypress")
    if "LUNA_TEST_BEGIN" in normalized_before:
        errors.append("boot continued before keypress")
    return errors


def validate_panic(text: str) -> list[str]:
    normalized = normalize_serial(text)
    errors = validate_boot_checks(text)
    matches = PANIC_REPORT_PATTERN.findall(normalized)
    if len(matches) != 1:
        errors.append(f"expected one structured panic report, got {len(matches)}")
    if "LUNA_TEST_DONE" in normalized:
        errors.append("selftests continued after the panic")
    return errors


def validate_silence(audio_log: Path) -> list[str]:
    if not audio_log.is_file():
        return ["SB16 audio capture missing"]
    data = audio_log.read_bytes()
    if not data.startswith(b"RIFF") or data[8:12] != b"WAVE":
        return ["SB16 audio capture is not a WAV file"]
    data_offset = data.find(b"data")
    if data_offset < 0 or data_offset + 8 >= len(data):
        return ["SB16 audio capture has no PCM data"]
    # QEMU may stop while idle, so ignore the unfinalized header sizes.
    pcm = data[data_offset + 8 :]
    if len(pcm) % 2:
        return ["SB16 audio capture has truncated PCM samples"]
    for offset in range(0, len(pcm), 2):
        sample = int.from_bytes(pcm[offset : offset + 2], "little", signed=True)
        if abs(sample) > SILENCE_PEAK_LIMIT:
            return ["SB16 boot selftest produced audible audio samples"]
    return []


def tail(text: str, lines: int = 40) -> str:
    return "\n".join(text.splitlines()[-lines:])


def run_variant(
    variant: Variant,
    source_disk: Path,
    timeout: float,
    expect_panic: bool = False,
    expect_prompt: bool = False,
) -> tuple[float, list[str], str, str]:
    with tempfile.TemporaryDirectory(prefix="luna-test-") as tmp:
        tmpdir = Path(tmp)
        disk = tmpdir / f"{variant.name}.raw"
        serial_log = tmpdir / "serial.log"
        stderr_log = tmpdir / "qemu.stderr"
        audio_log = tmpdir / "sb16.wav" if variant.sb16 else None
        shutil.copyfile(source_disk, disk)

        cmd = build_command(
            variant, disk, serial_log, monitor=expect_prompt, audio_log=audio_log
        )
        start = time.monotonic()
        prompt_seen = False
        before_key = ""
        with stderr_log.open("wb") as stderr:
            proc = subprocess.Popen(
                cmd,
                stdin=subprocess.PIPE if expect_prompt else subprocess.DEVNULL,
                stdout=subprocess.DEVNULL,
                stderr=stderr,
            )
            try:
                while True:
                    text = serial_log.read_text(errors="replace") if serial_log.exists() else ""
                    if (
                        expect_prompt
                        and not prompt_seen
                        and BOOT_PROMPT in normalize_serial(text)
                    ):
                        prompt_seen = True
                        before_key = text
                        assert proc.stdin is not None
                        proc.stdin.write(b"sendkey a\n")
                        proc.stdin.flush()
                    if expect_panic:
                        if "system halted\n" in normalize_serial(text):
                            break
                    elif DONE_PATTERN.search(text):
                        break
                    if proc.poll() is not None:
                        break
                    if time.monotonic() - start >= timeout:
                        break
                    time.sleep(0.05)
            finally:
                if proc.poll() is None:
                    proc.terminate()
                    try:
                        proc.wait(timeout=2)
                    except subprocess.TimeoutExpired:
                        proc.kill()
                        proc.wait()

        elapsed = time.monotonic() - start
        text = serial_log.read_text(errors="replace") if serial_log.exists() else ""
        qemu_stderr = stderr_log.read_text(errors="replace")
        audio_errors = validate_silence(audio_log) if audio_log else []
        if expect_panic:
            errors = validate_panic(text) + audio_errors
            if "system halted\n" not in normalize_serial(text):
                if elapsed >= timeout:
                    errors.append(f"timed out after {elapsed:.1f}s waiting for panic report")
                elif proc.returncode not in (0, -15):
                    errors.append(f"QEMU exited early with code {proc.returncode}")
                else:
                    errors.append("serial log ended without system halted")
            return elapsed, errors, text, qemu_stderr

        if expect_prompt:
            errors = validate_prompt(text, before_key)
            if not prompt_seen:
                errors.append("boot failure prompt did not appear")
        else:
            errors = validate_variant(text)
        errors += audio_errors
        if "LUNA_TEST_DONE " not in text:
            if elapsed >= timeout:
                errors.append(f"timed out after {elapsed:.1f}s waiting for markers")
            elif proc.returncode not in (0, -15):
                errors.append(f"QEMU exited early with code {proc.returncode}")
            else:
                errors.append("serial log ended without LUNA_TEST_DONE")
        return elapsed, errors, text, qemu_stderr


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--disk",
        type=Path,
        default=Path("build/test/luna_disk_test.raw"),
        help="test kernel disk image to copy for each boot",
    )
    parser.add_argument(
        "--bootcheck-disk",
        type=Path,
        default=Path("build/test/bootcheck/luna_disk_test.raw"),
        help="forced nonfatal boot-check failure test disk image",
    )
    parser.add_argument(
        "--panic-disk",
        type=Path,
        default=Path("build/test/panic/luna_disk_test.raw"),
        help="deliberate page-fault test disk image",
    )
    parser.add_argument(
        "--timeout", type=float, default=40.0, help="seconds per boot"
    )
    args = parser.parse_args()

    if not args.disk.is_file():
        print(f"error: test disk not found: {args.disk}", file=sys.stderr)
        return 2
    if not args.bootcheck_disk.is_file():
        print(f"error: bootcheck test disk not found: {args.bootcheck_disk}", file=sys.stderr)
        return 2
    if not args.panic_disk.is_file():
        print(f"error: panic test disk not found: {args.panic_disk}", file=sys.stderr)
        return 2

    all_ok = True
    for variant in VARIANTS:
        elapsed, errors, text, qemu_stderr = run_variant(
            variant, args.disk, args.timeout
        )
        if errors:
            all_ok = False
            print(
                f"[FAIL] {variant.name} ({elapsed:.1f}s): "
                + "; ".join(errors)
            )
            if text:
                print("serial tail:")
                print(tail(text))
            if qemu_stderr.strip():
                print("qemu stderr tail:")
                print(tail(qemu_stderr))
        else:
            print(
                f"[PASS] {variant.name} ({elapsed:.1f}s): "
                f"{len(EXPECTED_CASES)} cases, 0 failed"
            )

    prompt_variant = Variant("bootcheck_fail_16m", 16, True, True)
    elapsed, errors, text, qemu_stderr = run_variant(
        prompt_variant,
        args.bootcheck_disk,
        args.timeout,
        expect_prompt=True,
    )
    if errors:
        all_ok = False
        print(
            f"[FAIL] {prompt_variant.name} ({elapsed:.1f}s): "
            + "; ".join(errors)
        )
        if text:
            print("serial tail:")
            print(tail(text))
        if qemu_stderr.strip():
            print("qemu stderr tail:")
            print(tail(qemu_stderr))
    else:
        print(
            f"[PASS] {prompt_variant.name} ({elapsed:.1f}s): "
            "nonfatal failure prompt continued"
        )

    panic_variant = Variant("panic_page_fault_16m", 16, False, False)
    elapsed, errors, text, qemu_stderr = run_variant(
        panic_variant, args.panic_disk, args.timeout, expect_panic=True
    )
    if errors:
        all_ok = False
        print(
            f"[FAIL] {panic_variant.name} ({elapsed:.1f}s): "
            + "; ".join(errors)
        )
        if text:
            print("serial tail:")
            print(tail(text))
        if qemu_stderr.strip():
            print("qemu stderr tail:")
            print(tail(qemu_stderr))
    else:
        print(f"[PASS] {panic_variant.name} ({elapsed:.1f}s): page-fault panic report")

    return 0 if all_ok else 1


if __name__ == "__main__":
    sys.exit(main())
