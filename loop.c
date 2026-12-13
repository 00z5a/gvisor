#include <stdio.h>
#include <string.h>
#include <unistd.h>
__thread int tlsvar = 7;
volatile int n;
void tick(void) { n++; }
int main(int argc, char **argv) {
  tlsvar = 1234;
  if (argc > 1) { for (;;) sleep(1); }
  for (int i = 0; i < 3; i++) tick();
  printf("done n=%d\n", n);
  return 0;
}
