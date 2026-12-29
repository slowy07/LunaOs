# QEMU selftests

`make test` builds a test-only kernel with `-dLUNA_TEST` into `build/test/`
and boots it under QEMU. Normal `make` artifacts under `build/` are not
touched or overwritten.

The test kernel runs `kernel/test.asm` as the first service and emits
`LUNA_TEST_BEGIN`, one `LUNA_TEST_PASS <case>` or `LUNA_TEST_FAIL <case>`
line per case, and `LUNA_TEST_DONE passed=<n> failed=<n>` on COM1.

`tests/qemu_smoke.py` runs the same image under three variants:

- `sb16_net_16m`: SB16 and e1000 present, 16 MiB RAM
- `no_sb16_no_net_16m`: no SB16 or NIC, 16 MiB RAM
- `sb16_no_net_32m`: SB16 present, no NIC, 32 MiB RAM

Each boot uses a temporary copy of `build/test/luna_disk_test.raw`. A variant
passes only when all 21 named cases report pass and no failure or panic
output appears.

The test build also produces `build/test/panic/luna_disk_test.raw` from a
kernel built with `-dLUNA_TEST_PANIC`. Its test service reads an unmapped
address to raise a real page fault. The harness runs one boot and requires
exactly one structured panic report containing the page-fault message, all
GPR rows, RIP/RFLAGS, an eight-word stack snapshot, and `system halted`,
with no selftest output.

Requirements: `nasm`, `make`, `python3`, and `qemu-system-x86_64`.

## Native core library tests

`LunaOs-KUnit` tests `kernel/library.asm` on the host without booting QEMU. It assembles the library with NASM and calls routines through a small x86-64 invocation shim. From a checkout next to `LunaOs`:

```sh
cmake -S ../LunaOs-KUnit -B ../LunaOs-KUnit/build -DLUNAOS_ROOT="$PWD"
cmake --build ../LunaOs-KUnit/build
ctest --test-dir ../LunaOs-KUnit/build --output-on-failure
```

`ctest` runs two suites:

- `core_library`: native tests for page helpers, bit search, string operations, number formatting and parsing, value-to-size conversion, xorshift32, color blending and inversion, Bresenham lines, terminal rendering and cursor behavior, Bosu window and element rendering, and kernel panic diagnostic formatting (message fallback and truncation, registers, and stack snapshot).
- `lunaos_qemu_selftests`: runs `make test` in `LunaOs` for the QEMU kernel selftests and deliberate page-fault panic boot above.

Requirements for the native suite: `cmake`, a C++20 compiler, and `nasm`.
