# QEMU selftests

`make test` builds test-only images with `-dLUNA_TEST` into `build/test/`
and boots them under QEMU. Normal `make` artifacts under `build/` are not
touched or overwritten.

Every boot reports 18 Linux-style boot checks on COM1, for example
`core fundamental .... [pass]` and `dma .... [pass]`. Normal boot prints
only the pass lines. The test kernel then runs `kernel/test.asm` as the
first service and emits `LUNA_TEST_BEGIN`, one `LUNA_TEST_PASS <case>` or
`LUNA_TEST_FAIL <case>` line per case, and
`LUNA_TEST_DONE passed=<n> failed=<n>` on COM1.

`tests/qemu_smoke.py` runs the same image under four variants:

- `sb16_net_16m`: SB16 and e1000 present, 16 MiB RAM, 1 CPU
- `no_sb16_no_net_16m`: no SB16 or NIC, 16 MiB RAM, 1 CPU
- `sb16_no_net_32m`: SB16 present, no NIC, 32 MiB RAM, 1 CPU
- `smp_2cpu_16m`: SB16 and e1000 present, 16 MiB RAM, 2 CPUs

Each boot uses a temporary copy of `build/test/luna_disk_test.raw`. A variant
passes only when all 18 boot checks report `[pass]` in order, all 22 named
cases report pass, and no failure or panic output appears. For variants with
an SB16, QEMU captures card output to a WAV file and the harness requires the
boot selftest samples to stay within a small silence tolerance. In the
`smp_2cpu_16m` variant the AP enters `kernel_test_smp_worker` instead of the
task scheduler; the `heap_alloc_free` case uses it to run concurrent heap and
physical-page allocation traffic and to race whole-range releases.

`make test` also builds and boots two more images:

- `build/test/bootcheck/luna_disk_test.raw` is built with
  `-dLUNA_TEST_BOOTCHECK_FAIL`. Its sb16 check is forced through the
  nonfatal failure path, reporting `sb16 .... [fail]`, a verbose reason
  line, and `press any to continue`. The harness waits at the prompt without
  selftest output, sends `sendkey a` over the QEMU monitor, then requires
  the other 17 checks to pass and all 22 selftest cases to complete.
- `build/test/panic/luna_disk_test.raw` is built with
  `-dLUNA_TEST_PANIC`. Its test service reads an unmapped address to raise a
  real page fault. The harness requires all boot checks to pass, exactly one
  structured panic report containing the page-fault message, all GPR rows,
  RIP/RFLAGS, an eight-word stack snapshot, and `system halted`, with no
  selftest output.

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
- `lunaos_qemu_selftests`: runs `make test` in `LunaOs` for the QEMU boot checks, kernel selftests, forced nonfatal prompt boot, and deliberate page-fault panic boot above.

Requirements for the native suite: `cmake`, a C++20 compiler, and `nasm`.
