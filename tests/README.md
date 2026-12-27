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
passes only when all 20 named cases report pass and no failure or panic
output appears.

Requirements: `nasm`, `make`, `python3`, and `qemu-system-x86_64`.
