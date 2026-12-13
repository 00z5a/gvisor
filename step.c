#include <signal.h>
#include <stdio.h>
#include <sys/ptrace.h>
#include <sys/uio.h>
#include <sys/user.h>
#include <sys/wait.h>
#include <unistd.h>
static unsigned long pc(pid_t c) {
  struct user_regs_struct r;
  struct iovec io = {&r, sizeof(r)};
  ptrace(PTRACE_GETREGSET, c, 1, &io);
  return r.pc;
}
int main(void) {
  pid_t c = fork();
  if (c == 0) {
    ptrace(PTRACE_TRACEME, 0, 0, 0);
    raise(SIGSTOP);
    _exit(0);
  }
  int st;
  waitpid(c, &st, 0);
  for (int i = 0; i < 3; i++) {
    unsigned long before = pc(c);
    long r = ptrace(PTRACE_SINGLESTEP, c, 0, 0);
    waitpid(c, &st, 0);
    if (WIFEXITED(st)) { printf("step %d: ret=%ld, tracee ran to exit\n", i, r); return 0; }
    printf("step %d: ret=%ld stopsig=%d pc_delta=%ld\n", i, r, WSTOPSIG(st), (long)(pc(c) - before));
  }
  return 0;
}
