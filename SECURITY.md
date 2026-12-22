# Security Policy

LunaOs is an experimental hobby OS, so security support is best effort.

## Supported versions

Fixes land on the latest default branch. Older commits and unreleased development builds don't get guaranteed backports.

## Reporting a vulnerability

Please don't report security bugs through public GitHub issues, discussions, or pull requests.

Use GitHub private vulnerability reporting:

1. Open the [LunaOs repository](https://github.com/slowy07/LunaOs).
2. Go to the **Security** tab.
3. Open **Advisories**.
4. Click **Report a vulnerability**.
5. Describe the issue with as much detail as you can.

These reports stay private and are only visible to repository maintainers. If private reporting isn't available, contact the maintainer through GitHub and ask for a private channel. Keep the details private until a fix is ready.

## What to include

Include what you can:

- The kind of bug, such as memory corruption, privilege escalation, a race, or an overflow.
- The affected subsystem, module, or file.
- The commit hash or build where you found it.
- What the bug allows an attacker to do.
- Steps to reproduce and a minimal PoC if you have one.
- A fix idea if you have one.

Remove passwords, private keys, personal data, and other sensitive info from logs or attachments.

## In scope

- Kernel and memory management: page tables, allocator bugs, corruption, use-after-free, double free, stack overflow.
- Process and scheduler: isolation, cross-process access, scheduling races, SMP sync, privilege escalation.
- Interrupts and hardware: IDT, exception handling, APIC, IO-APIC, ACPI parsing, drivers.
- VFS and storage: path handling, file data, disk access, metadata validation.
- Network and services: 82540EM driver, ARP/IPv4/ICMP/TCP parsing, HTTP service, remote code execution.
- Boot and init: bootloader, kernel loading, init flow, memory layout.
- Build and repo: official build scripts, artifacts, releases, distribution.

## Out of scope

Unless there's a real security impact:

- Crashes without a security angle, stability, and performance issues.
- Bugs in emulators or unrelated third-party software.
- Physical access attacks that don't rely on a LunaOs flaw.
- Social engineering against maintainers.

## Disclosure

If you report a bug, please:

- Give maintainers time to investigate and fix it.
- Don't publish details before a coordinated disclosure.
- Don't access, modify, or destroy data you don't own.
- Don't disrupt services or run destructive tests.

The maintainer will try to acknowledge the report, validate the bug, assess impact, fix and test it, then coordinate disclosure and publish an advisory when ready. There is no fixed response or fix deadline.

Fixes and advisories are published in this repository and in GitHub Security Advisories.
