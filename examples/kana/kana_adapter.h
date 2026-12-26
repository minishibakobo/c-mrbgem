#ifndef KANA_ADAPTER_H
#define KANA_ADAPTER_H
#include "kana_c.h"

int kana_start(void);
const char *kana_read(const char *text, unsigned flags);
int kana_status(void);
#endif
