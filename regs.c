#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/auxv.h>
#include <sys/prctl.h>
#include <sys/ptrace.h>
#include <sys/syscall.h>
#include <sys/uio.h>
#include <sys/utsname.h>
#include <sys/wait.h>
#include <unistd.h>

static long rs(int req, pid_t c, long type, void *p, size_t *len) {
  struct iovec io = {p, *len};
  long r = ptrace(req, c, type, &io);
  *len = io.iov_len;
  return r;
}

int main(void) {
  uint64_t tp = (uint64_t)__builtin_thread_pointer();
  pid_t c = fork();
  if (c == 0) {
    ptrace(PTRACE_TRACEME, 0, 0, 0);
    pid_t self = getpid();
    register long x8 asm("x8") = SYS_kill;
    register long x0 asm("x0") = self;
    register long x1 asm("x1") = SIGSTOP;
    asm volatile("movi v8.16b, #0x5a\n svc #0" : "+r"(x0) : "r"(x8), "r"(x1) : "v8", "memory");
    /* syscall-change test */
    long r = syscall(SYS_getppid);
    _exit(r == getpid() ? 42 : (r == getppid() ? 43 : 44));
  }
  int st;
  waitpid(c, &st, 0);
  long types[] = {1, 2, 0x401, 0x402, 0x403, 0x404, 0x405, 0x406, 0x409};
  for (unsigned i = 0; i < sizeof(types) / sizeof(*types); i++) {
    unsigned char buf[8192] = {0};
    size_t len = sizeof(buf);
    errno = 0;
    long r = rs(PTRACE_GETREGSET, c, types[i], buf, &len);
    printf("GETREGSET 0x%lx: ret=%ld err=%s", types[i], r, r ? strerror(errno) : "-");
    if (!r) printf(" len=%zu", len);
    if (!r && types[i] == 2) printf(" v8byte=0x%02x", buf[8 * 16]);
    if (!r && types[i] == 0x401) printf(" tls_match=%d", *(uint64_t *)buf == tp);
    printf("\n");
  }
  ptrace(PTRACE_SYSCALL, c, 0, 0);
  waitpid(c, &st, 0); /* entry of getppid */
  int nr = SYS_getpid;
  size_t len = sizeof(nr);
  errno = 0;
  long r = rs(PTRACE_SETREGSET, c, 0x404, &nr, &len);
  printf("SETREGSET NT_ARM_SYSTEM_CALL: ret=%ld err=%s\n", r, r ? strerror(errno) : "-");
  ptrace(PTRACE_CONT, c, 0, 0);
  waitpid(c, &st, 0);
  if (WIFSTOPPED(st)) { ptrace(PTRACE_CONT, c, 0, 0); waitpid(c, &st, 0); }
  printf("child exit=%d (42: syscall was changed, 43: not changed)\n", WEXITSTATUS(st));

  static char alt[8192];
  stack_t ss = {.ss_sp = alt, .ss_size = 4096};
  errno = 0;
  r = sigaltstack(&ss, 0);
  printf("sigaltstack(4096): ret=%ld err=%s\n", r, r ? strerror(errno) : "-");
  struct { const char *n; int op; long a; } pr[] = {
      {"SET_TAGGED_ADDR_CTRL", 55, 1}, {"GET_TAGGED_ADDR_CTRL", 56, 0},
      {"PAC_RESET_KEYS", 54, 0}, {"PAC_GET_ENABLED_KEYS", 61, 0}, {"SVE_GET_VL", 51, 0}};
  for (unsigned i = 0; i < 5; i++) {
    errno = 0;
    r = prctl(pr[i].op, pr[i].a, 0, 0, 0);
    printf("prctl %s: ret=%ld err=%s\n", pr[i].n, r, r < 0 ? strerror(errno) : "-");
  }
  struct utsname u;
  uname(&u);
  printf("machine=%s HWCAP=0x%lx HWCAP2=0x%lx\n", u.machine, getauxval(AT_HWCAP), getauxval(AT_HWCAP2));
  return 0;
}
