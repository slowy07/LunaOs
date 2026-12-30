# LunaOs build. Stage order is build order: the kernel embeds the library and
# apps, stage 2 is built with the kernel size, the boot sector is built with
# the stage 2 size, and disk.asm joins the three into one image.
WIDTH  = 1920
HEIGHT = 1080

APPS = fetch free init wello cat console hello ls lulu redia shell calculator tetris tm beep

# Every nasm target incbin's or %include's other sources, and none of the rules
# below could track that chain. One glob makes any source edit rebuild anything
# that could embed it: the build takes under a second, so over-rebuilding is
# free and a stale binary is not.
ALL_ASM := $(shell find . -name '*.asm' -not -path './build/*')

.PHONY: all run-qemu debug clean test

all: build/luna_disk.raw

build:
	mkdir -p build

# User applications. The pattern rule only matches names that exist under
# software/, so it cannot shadow the explicit rules below.
build/%: software/%.asm $(ALL_ASM) | build
	nasm -f bin $< -o $@

# Application support library, incbin'd by the kernel.
build/library: kernel/library.asm $(ALL_ASM) | build
	nasm -f bin $< -o $@

# Application-support module, incbin'd by the kernel alongside the VFS files.
build/boot: kernel/init/boot.asm $(ALL_ASM) | build
	nasm -f bin $< -o $@

# The kernel embeds all twelve upstream applications, boot, library and the two
# files under fs/ as its initial VFS image, so every one of them is a real
# prerequisite. Upstream's shell script built them in a fixed order and never
# had to declare this; the dependency has to be stated here.
KERNEL_VFS_APPS = fetch shell hello tm console ls cat lulu redia calculator tetris beep
KERNEL_VFS_DEPS = $(addprefix build/,$(KERNEL_VFS_APPS)) build/boot build/library \
                  fs/etc/hostname fs/var/welcome.txt

# 64-bit kernel, included in the disk image by disk.asm.
build/kernel: kernel.asm $(KERNEL_VFS_DEPS) $(ALL_ASM) | build
	nasm -f bin $< -o $@

# Recursive assignment, so the size is read when the recipe runs and the
# dependency has already been built. A := assignment would be expanded at
# parse time, before build/kernel exists, and would embed a stale size.
KERNEL_SIZE = $(shell wc -c < build/kernel)

# Stage 2: graphics, protected mode, long mode, IDT, disk load.
# WIDTH/HEIGHT feed the stage 2 preprocessor defines, so the Makefile itself is
# a prerequisite, otherwise editing the resolution rebuilds nothing.
build/luna_stage2: luna/luna.asm build/kernel Makefile | build
	nasm -f bin $< -o $@ \
	  -dKERNEL_FILE_SIZE_bytes=$(KERNEL_SIZE) \
	  -dSELECTED_VIDEO_WIDTH_pixel=$(WIDTH) \
	  -dSELECTED_VIDEO_HEIGHT_pixel=$(HEIGHT)

STAGE2_SIZE = $(shell wc -c < build/luna_stage2)

# Stage 1: master boot record, 512 bytes.
build/bootsector: luna/bootsector.asm build/luna_stage2 | build
	nasm -f bin $< -o $@ -dZERO_FILE_SIZE_bytes=$(STAGE2_SIZE)

# Disk image, 1 MiB.
build/luna_disk.raw: disk.asm build/bootsector build/luna_stage2 build/kernel | build
	nasm -f bin $< -o $@

run-qemu: build/luna_disk.raw
	qemu-system-x86_64 -drive file=build/luna_disk.raw,media=disk,format=raw \
	  -m 16 -smp 2 -rtc base=localtime -device sb16 \
	  -display gtk,zoom-to-fit=on

debug: build/luna_disk.raw
	qemu-system-x86_64 -drive file=build/luna_disk.raw,media=disk,format=raw \
	  -m 16 -smp 2 -rtc base=localtime -device sb16 -s -S &
	gdb -x debug.gdb

build/test:
	mkdir -p build/test

build/test/kernel: kernel.asm $(KERNEL_VFS_DEPS) $(ALL_ASM) | build/test
	nasm -f bin $< -o $@ -dLUNA_TEST

TEST_KERNEL_SIZE = $(shell wc -c < build/test/kernel)

build/test/luna_stage2: luna/luna.asm build/test/kernel Makefile | build/test
	nasm -f bin $< -o $@ -dLUNA_TEST \
	  -dKERNEL_FILE_SIZE_bytes=$(TEST_KERNEL_SIZE) \
	  -dSELECTED_VIDEO_WIDTH_pixel=$(WIDTH) \
	  -dSELECTED_VIDEO_HEIGHT_pixel=$(HEIGHT)

TEST_STAGE2_SIZE = $(shell wc -c < build/test/luna_stage2)

build/test/bootsector: luna/bootsector.asm build/test/luna_stage2 | build/test
	nasm -f bin $< -o $@ -dZERO_FILE_SIZE_bytes=$(TEST_STAGE2_SIZE)

build/test/luna_disk_test.raw: disk.asm build/test/bootsector build/test/luna_stage2 build/test/kernel | build/test
	nasm -f bin $< -o $@ -dLUNA_TEST

# Deliberate page-fault image: exercises the implicit exception panic path.
build/test/panic:
	mkdir -p build/test/panic

build/test/panic/kernel: kernel.asm $(KERNEL_VFS_DEPS) $(ALL_ASM) | build/test/panic
	nasm -f bin $< -o $@ -dLUNA_TEST -dLUNA_TEST_PANIC

PANIC_KERNEL_SIZE = $(shell wc -c < build/test/panic/kernel)

build/test/panic/luna_stage2: luna/luna.asm build/test/panic/kernel Makefile | build/test/panic
	nasm -f bin $< -o $@ -dLUNA_TEST \
	  -dKERNEL_FILE_SIZE_bytes=$(PANIC_KERNEL_SIZE) \
	  -dSELECTED_VIDEO_WIDTH_pixel=$(WIDTH) \
	  -dSELECTED_VIDEO_HEIGHT_pixel=$(HEIGHT)

PANIC_STAGE2_SIZE = $(shell wc -c < build/test/panic/luna_stage2)

build/test/panic/bootsector: luna/bootsector.asm build/test/panic/luna_stage2 | build/test/panic
	nasm -f bin $< -o $@ -dZERO_FILE_SIZE_bytes=$(PANIC_STAGE2_SIZE)

build/test/panic/luna_disk_test.raw: disk.asm build/test/panic/bootsector build/test/panic/luna_stage2 build/test/panic/kernel | build/test/panic
	nasm -f bin $< -o $@ -dLUNA_TEST -dLUNA_TEST_PANIC

# Forced nonfatal boot-check failure: exercises the verbose prompt path.
build/test/bootcheck:
	mkdir -p build/test/bootcheck

build/test/bootcheck/kernel: kernel.asm $(KERNEL_VFS_DEPS) $(ALL_ASM) | build/test/bootcheck
	nasm -f bin $< -o $@ -dLUNA_TEST -dLUNA_TEST_BOOTCHECK_FAIL

BOOTCHECK_KERNEL_SIZE = $(shell wc -c < build/test/bootcheck/kernel)

build/test/bootcheck/luna_stage2: luna/luna.asm build/test/bootcheck/kernel Makefile | build/test/bootcheck
	nasm -f bin $< -o $@ -dLUNA_TEST \
	  -dKERNEL_FILE_SIZE_bytes=$(BOOTCHECK_KERNEL_SIZE) \
	  -dSELECTED_VIDEO_WIDTH_pixel=$(WIDTH) \
	  -dSELECTED_VIDEO_HEIGHT_pixel=$(HEIGHT)

BOOTCHECK_STAGE2_SIZE = $(shell wc -c < build/test/bootcheck/luna_stage2)

build/test/bootcheck/bootsector: luna/bootsector.asm build/test/bootcheck/luna_stage2 | build/test/bootcheck
	nasm -f bin $< -o $@ -dZERO_FILE_SIZE_bytes=$(BOOTCHECK_STAGE2_SIZE)

build/test/bootcheck/luna_disk_test.raw: disk.asm build/test/bootcheck/bootsector build/test/bootcheck/luna_stage2 build/test/bootcheck/kernel | build/test/bootcheck
	nasm -f bin $< -o $@ -dLUNA_TEST -dLUNA_TEST_BOOTCHECK_FAIL

test: build/test/luna_disk_test.raw build/test/panic/luna_disk_test.raw build/test/bootcheck/luna_disk_test.raw
	python3 tests/qemu_smoke.py --disk build/test/luna_disk_test.raw --bootcheck-disk build/test/bootcheck/luna_disk_test.raw --panic-disk build/test/panic/luna_disk_test.raw

clean:
	rm -rf build
