#include <pthread.h>
#include <unistd.h>
__thread int tlsvar = 7;
void stop_here(void) { asm volatile("" ::: "memory"); }
static void *worker(void *a) { tlsvar = 1234; stop_here(); return a; }
int main(void) {
  pthread_t t;
  pthread_create(&t, 0, worker, 0);
  pthread_join(t, 0);
  return 0;
}
