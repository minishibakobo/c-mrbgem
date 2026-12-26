#include "counter.h"
#include "step.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
struct counter { int value; char text[64]; };
counter_t *counter_new(int start) { counter_t *c = calloc(1, sizeof *c); if (c) c->value = start; return c; }
void counter_free(counter_t *c) { free(c); }
counter_result_t counter_add(counter_t *c, int32_t n) { if (n > 100) return COUNTER_FULL; c->value += n * STEP; return COUNTER_OK; }
bool counter_is_even(const counter_t *c) { return c->value % 2 == 0; }
const char *counter_label(counter_t *c, const char *prefix, size_t length) {
  if (!length) return NULL;
  snprintf(c->text, sizeof c->text, "%.*s%d", (int)length, prefix, c->value);
  return c->text;
}
double counter_half(const counter_t *c) { return c->value / 2.0; }
float counter_scale(float by, bool twice) { return twice ? by * 2 : by; }
int counter_hash(const counter_t *c) { return c->value; }
