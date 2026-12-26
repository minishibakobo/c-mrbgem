#ifndef COUNTER_H
#define COUNTER_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
typedef struct counter counter_t;
typedef enum { COUNTER_OK, COUNTER_FULL = 5, COUNTER_NEXT } counter_result_t;
typedef struct { int x; } counter_point_t;
typedef int64_t counter_wide_t;
typedef void (*counter_fn)(void *context);
counter_t *counter_new(int start);
void counter_free(counter_t *counter);
counter_result_t counter_add(counter_t *counter, int32_t end);
bool counter_is_even(const counter_t *counter);
const char *counter_label(counter_t *counter, const char *prefix, size_t length);
double counter_half(const counter_t *counter);
float counter_scale(float by, bool twice);
int counter_read(counter_t *counter, char *out, size_t capacity);
void counter_each(counter_t *counter, counter_fn fn, void *context);
void counter_move(counter_point_t point);
void counter_place(counter_point_t *point);
counter_wide_t counter_wide(void);
int counter_format(const char *format, ...);
int counter_hash(const counter_t *counter);
static inline int counter_one(void) { return 1; }
#endif
