// mte_write.s - deterministic MTE-tagged-pointer write test for the SUSFS LKM
//
// Usage (as root on device):
//   mte_write /proc/susfs_hide_mounts "add /mte-tagged-pointer"
// The second argument must be exactly 23 bytes.
//
// The program enables the arm64 tagged-address ABI for its thread via
// prctl(PR_SET_TAGGED_ADDR_CTRL=55, PR_TAGGED_ADDR_ENABLE=1, 0, 0, 0), then
// writes 23 bytes through a user pointer whose top byte is forced to 0xb4:
//   buf = argv[2] | 0xb400000000000000
// That is the same MTE tag value seen in the 2026-12-27 Oops in the old
// fix/218-async-init LKM (susfs_copyin raw `src < TASK_SIZE` misclassified
// the tagged pointer and took the kernel-side memcpy branch).
//
// Exit status = write() return if >= 0, else -errno; open failure exits with
// openat()'s errno (e.g. 2 = ENOENT); 201 = prctl failed.
//
// Freestanding AArch64 ELF (no libc). Assemble with llvm-mc and wrap the .text
// in an ET_EXEC ELF at 0x400000 (entry = 0x400078, one RX PT_LOAD), or link
// with an aarch64 toolchain using -nostdlib -static -e _start.

.text
.global _start
_start:
    // prctl(PR_SET_TAGGED_ADDR_CTRL=55, PR_TAGGED_ADDR_ENABLE=1, 0, 0, 0)
    mov x0, #55
    mov x1, #1
    mov x2, #0
    mov x3, #0
    mov x4, #0
    mov x8, #167            // __NR_prctl
    svc #0
    cbnz x0, fail_prctl

    // fd = openat(AT_FDCWD, argv[1], O_WRONLY, 0)
    movn x0, #99            // AT_FDCWD = -100
    ldr x1, [sp, #16]       // argv[1]
    mov x2, #1              // O_WRONLY
    mov x3, #0
    mov x8, #56             // __NR_openat
    svc #0
    mov x19, x0
    tbnz x19, #63, fail_open

    // write(fd, (char*)argv[2] | 0xb400000000000000, 23)
    ldr x1, [sp, #24]       // argv[2]
    movz x2, #0xb400, lsl #48
    orr x1, x1, x2          // tag top byte 0xb4
    mov x0, x19
    mov x2, #23
    mov x8, #64             // __NR_write
    svc #0
    mov x20, x0

    // close(fd)
    mov x0, x19
    mov x8, #57             // __NR_close
    svc #0

    // exit(write_ret >= 0 ? write_ret : -write_ret)
    mov x0, x20
    cmp x0, #0
    b.ge do_exit
    neg x0, x0
do_exit:
    mov x8, #93             // __NR_exit
    svc #0

fail_prctl:
    mov x0, #201
    mov x8, #93
    svc #0

fail_open:
    neg x0, x19             // exit with errno (e.g. 2 = ENOENT)
    mov x8, #93
    svc #0
