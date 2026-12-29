// something that spins, with a name, inside a system library and inside itself
#import <Foundation/Foundation.h>
#include <pthread.h>
__attribute__((noinline)) double putar(double x) { for (int i = 0; i < 100000; i++) x = x * 1.0000001 + 1; return x; }
__attribute__((noinline)) static void *kerja(void *a) { pthread_setname_np("muter"); volatile double x = 1; for (;;) { x = putar(x); @autoreleasepool { [NSString stringWithFormat:@"%f", x]; } } }
int main() { pthread_t t; pthread_create(&t, 0, kerja, 0); pause(); }
