#include "kana_adapter.h"

extern const uint32_t kana_dictionary[];
extern const size_t kana_dictionary_bytes;

static kana_reader_t reader;
static kana_workspace_t work;
static char out[1024];
static int status;

int kana_start(void) { return kana_open(&reader, kana_dictionary, kana_dictionary_bytes); }

const char *kana_read(const char *text, unsigned flags) {
  status = kana_convert(&reader, &work, text, out, sizeof out, flags);
  return status < 0 ? NULL : out;
}

int kana_status(void) { return status; }
