#ifndef KOYORI_ADAPTER_H
#define KOYORI_ADAPTER_H
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif
bool koyori_prepare(const char *kana);
int koyori_play(void);
const char *koyori_phones(void);
const char *koyori_error(void);
const char *koyori_pcm(int at);
void koyori_clear(void);
#ifdef __cplusplus
}
#endif
#endif
