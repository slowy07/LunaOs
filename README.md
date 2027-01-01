![image](.github/banner.png)

# LunaOs

LunaOs is a small operating system written in x86-64 assembly. It boots into a graphical desktop and includes a round-robin scheduler, 4-level paging, a VFS, an interactive shell, and a basic HTTP service over the i82540EM NIC. It was formerly called aidenOS.

## Requirements

- nasm
- qemu-system-x86_64

## Build and run

```sh
make          # builds build/luna_disk.raw
make run-qemu # builds and boots QEMU (16 MiB RAM, 2 CPUs, 1920x1080, SB16)
make debug    # builds and starts QEMU paused for gdb
```

The Makefile assembles the boot sector, stage 2, kernel, support library, and the twelve apps embedded in the kernel's initial VFS. Everything goes into one 1 MiB disk image.

To test the network stack and HTTP service, boot with a NIC and a host port forward (the guest IP is 10.0.0.64):

```sh
qemu-system-x86_64 -drive file=build/luna_disk.raw,media=disk,format=raw \
  -m 16 -smp 2 -rtc base=localtime -display gtk,zoom-to-fit=on \
  -device sb16 \
  -netdev user,id=n0,net=10.0.0.0/24,host=10.0.0.2,hostfwd=tcp::8080-10.0.0.64:80 \
  -device e1000,netdev=n0

curl http://127.0.0.1:8080/       # HTTP 200, LunaOS page
curl http://127.0.0.1:8080/nope  # HTTP 404
```

## Testing

Kernel selftests boot a test-only image under QEMU:

```sh
make test
```

The test build writes to `build/test/`, checks that every boot reports its 18 module boot checks as `pass`, and runs 22 cases covering memory, heap allocation, page validation, VFS, IPC, streams, tasks, RTC, DMA, SB16, storage, networking, GDT/IDT descriptors, boot modes, PS/2 keyboard input, and PCI enumeration. A forced-failure image verifies the verbose nonfatal prompt and keypress continuation, while a panic image deliberately triggers a page fault to verify the structured kernel panic report and halt path. See [tests/README.md](tests/README.md) for the QEMU variants and serial output format.

Native host tests for `kernel/library.asm` live in the sibling `LunaOs-KUnit` project. They assemble the core library with NASM and execute its routines through a small x86-64 invocation shim, without booting QEMU:

```sh
cmake -S ../LunaOs-KUnit -B ../LunaOs-KUnit/build -DLUNAOS_ROOT="$PWD"
cmake --build ../LunaOs-KUnit/build
ctest --test-dir ../LunaOs-KUnit/build --output-on-failure
```

`ctest` runs both `core_library` and `lunaos_qemu_selftests`. The native suite covers page helpers, bit search, string operations, number formatting and parsing, value-to-size conversion, xorshift32, color blending and inversion, Bresenham lines, terminal rendering and cursor behavior, Bosu window and element rendering, and kernel panic diagnostic formatting including message fallback, message truncation, register and stack snapshots.

## Shell

The shell runs as `/bin/shell` and prompts with `root@lunaos:<cwd>$`. Internal commands are `clear`, `exit`, `cd`, `echo`, `kill`, `pidof`, `mkdir`, `rm`, `rmdir`, and `help`. `rm` removes files, `rm -r` or `rm -rf` removes directories recursively, and `rmdir` removes an empty directory. Anything else is treated as a program name under `/bin/`.

## Documentation

Module docs live in a `docs/` directory next to the code they describe.

| File | What it covers |
|------|----------------|
| `docs/config.txt` | Shared constants: pages, shifts, masks, scancodes, terminal sequences, colors |
| `kernel/docs/kernel.txt` | Kernel entry, boot flow, memory layout, include order |
| `kernel/docs/init.txt` | Kernel init chain and AP boot path |
| `kernel/docs/data.txt` | Kernel globals, GDT/TSS/IDT headers, video state |
| `kernel/docs/panic.txt` | Kernel panic diagnostic report, state, and formatter |
| `kernel/docs/heap.txt` | Page-backed kernel heap allocator API, layout, and locking |
| `kernel/docs/vfs.txt` | VFS knots, path resolution, file data blocks, file ops |
| `kernel/docs/service.txt` | Syscall classes, IDs, flags, and calling conventions |
| `kernel/docs/exec.txt` | Process loading, address space layout, iretq frame |
| `kernel/docs/macro_lock.txt` | Spinlock macro |
| `kernel/init/docs/vfs.txt` | VFS setup and file preloading |
| `kernel/init/docs/data.txt` | Init strings, services list, VFS tables, embedded binaries |
| `kernel/init/docs/ps2.txt` | PS/2 mouse and keyboard setup |
| `kernel/init/docs/serial.txt` | COM1 init entry point |
| `kernel/init/docs/dma.txt` | ISA DMA init and boot selftest entry point |
| `kernel/init/docs/sb16.txt` | Sound Blaster 16 detection, IRQ setup, and boot DMA selftest |
| `kernel/service/docs/wm.txt` | Window manager service and window API |
| `kernel/driver/docs/serial.txt` | COM1 driver |
| `kernel/driver/docs/dma.txt` | ISA DMA controller driver, channels, and API |
| `kernel/driver/docs/sb16.txt` | Sound Blaster 16 ISA DMA playback client |
| `tests/README.md` | QEMU selftest harness and native core library test coverage |

## Applications

The initial VFS image includes these `/bin` apps: beep, calculator, cat, console, fetch, hello, lulu, ls, redia, shell, tetris, tm. It also has `/etc/hostname` and `/var/welcome.txt`.

## Key Systems

| System | What it does |
|--------|--------------|
| Video | 32bpp LFB framebuffer with VESA resolution from the bootloader, bitmap font rendering, cursor nesting lock, and line scrolling in the terminal library |
| Font | Terminus 6x12 bitmap glyphs in `kernel/library/font.asm`, metrics in `kernel/library/font/header.asm` |
| Paging | Boot stage uses 2 MiB pages; the kernel uses 4-level 4 KiB page tables (PML4, PDPT, PD, PT) |
| Memory | Bitmap physical page allocator, page-backed kernel heap with coalescing, and SIMD copy through `macro_copy` (256 B per iteration) |
| ACPI | RSDP v1/v2 detection, RSDT/XSDT support, MADT parsing for LAPIC and IO-APIC |
| Scheduling | Round-robin scheduler on the 1024 Hz APIC timer, with per-task flags for active, closed, service, processing, secured, and thread |
| APIC / SMP | Local APIC timer, IO-APIC routing, SMP bring-up through a real-mode trampoline, IPI startup, per-CPU GDT TSS entries |
| Drivers | PS/2 keyboard and mouse, RTC, PCI, IDE ATA/ATAPI, Intel 82540EM NIC, ISA DMA (kernel-only, 8/16-bit, auto-init), Sound Blaster 16 ISA DMA playback selftest |
| Audio | Sound Blaster 16 8-bit mono PCM playback at 8000 Hz through kernel-only ISA DMA; `AUDIO` syscall and `/bin/beep` |
| Network | 82540EM TX/RX rings and interrupts plus ARP, IPv4, ICMP, TCP, and HTTP on port 80 |
| IPC | Message pools shared by apps and window manager events |
| Streams | Per-task input/output streams with reference counts; GC releases closed task streams and cleans up failed launches |
| VFS | Hierarchical VFS with 285-byte knots, multi-block directories and files, `.` and `..` symlinks, and file and directory remove |
| Shell | `/bin/shell` with `root@lunaos:<cwd>$`, path-aware `cd`, built-ins, and `/bin` program launch |
| Services | GC, WM, GUI, network transmit, network service, and HTTP service, started at boot |
| Color | ARGB alpha blending and inversion through `library_color_alpha` and `library_color_alpha_invert` |

Security reports are covered in [SECURITY.md](SECURITY.md).

## References

| Topic | Link |
|-------|------|
| x86-64 long mode | [wiki.osdev.org/x86-64](https://wiki.osdev.org/x86-64) |
| Linear framebuffer | [wiki.osdev.org/Drawing_In_a_Linear_Framebuffer](https://wiki.osdev.org/Drawing_In_a_Linear_Framebuffer) |
| VGA fonts | [wiki.osdev.org/VGA_Fonts](https://wiki.osdev.org/VGA_Fonts) |
| ACPI | [wiki.osdev.org/ACPI](https://wiki.osdev.org/ACPI) |
| APIC / IO-APIC | [wiki.osdev.org/APIC](https://wiki.osdev.org/APIC) |
| APIC timer | [wiki.osdev.org/APIC_timer](https://wiki.osdev.org/APIC_timer) |
| Paging | [wiki.osdev.org/Paging](https://wiki.osdev.org/Paging) |
| Page frame allocation | [wiki.osdev.org/Page_Frame_Allocation](https://wiki.osdev.org/Page_Frame_Allocation) |
| GDT | [wiki.osdev.org/GDT_Tutorial](https://wiki.osdev.org/GDT_Tutorial) |
| IDT | [wiki.osdev.org/IDT](https://wiki.osdev.org/IDT) |
| RTC / CMOS | [wiki.osdev.org/RTC](https://wiki.osdev.org/RTC) |
| Kernel panic | [wiki.osdev.org/Kernel_Panic](https://wiki.osdev.org/Kernel_Panic) |
| ISA DMA | [wiki.osdev.org/ISA_DMA](https://wiki.osdev.org/ISA_DMA) |
| Sound Blaster 16 | [wiki.osdev.org/Sound_Blaster_16](https://wiki.osdev.org/Sound_Blaster_16) |
| SMP | [wiki.osdev.org/SMP](https://wiki.osdev.org/SMP) |
| IPI | [wiki.osdev.org/IPI](https://wiki.osdev.org/IPI) |
| Real mode | [wiki.osdev.org/Real_Mode](https://wiki.osdev.org/Real_Mode) |
| Protected mode | [wiki.osdev.org/Protected_Mode](https://wiki.osdev.org/Protected_Mode) |
| PS/2 keyboard | [wiki.osdev.org/PS/2_Keyboard](https://wiki.osdev.org/PS/2_Keyboard) |
| PCI | [wiki.osdev.org/PCI](https://wiki.osdev.org/PCI) |
| Intel 8254x NIC | [wiki.osdev.org/Intel_8254x](https://wiki.osdev.org/Intel_8254x) |
| Round-robin scheduler | [wiki.osdev.org/Scheduling_Algorithms](https://wiki.osdev.org/Scheduling_Algorithms) |
| Context switching | [wiki.osdev.org/Context_Switching](https://wiki.osdev.org/Context_Switching) |
| SSE / SIMD | [wiki.osdev.org/SSE](https://wiki.osdev.org/SSE) |
| IPC | [wiki.osdev.org/Inter_Process_Communication](https://wiki.osdev.org/Inter_Process_Communication) |
| VFS | [wiki.osdev.org/VFS](https://wiki.osdev.org/VFS) |
