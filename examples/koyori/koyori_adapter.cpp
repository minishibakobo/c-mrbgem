#include "koyori_adapter.h"
#include "KoyoriVoice.h"

#include <cstdint>
#include <vector>

static koyori::Voice voice;
static std::vector<int16_t> pcm;

static bool keep(const int16_t *samples, int count) {
  pcm.insert(pcm.end(), samples, samples + count);
  return true;
}

bool koyori_prepare(const char *kana) { return voice.prepare(kana); }
int koyori_play(void) { return voice.play(keep) ? int(pcm.size()) : -1; }
const char *koyori_phones(void) { return voice.phones().c_str(); }
const char *koyori_error(void) { return voice.error().c_str(); }
void koyori_clear(void) { pcm.clear(); }

const char *koyori_pcm(int at) {
  static const char digits[] = "0123456789abcdef";
  static char line[64 * 4 + 1];
  int n = 0;
  for (; n < 64 && at + n < int(pcm.size()); n++) {
    const uint16_t sample = uint16_t(pcm[at + n]);
    for (int i = 0; i < 4; i++) line[n * 4 + i] = digits[sample >> (12 - 4 * i) & 15];
  }
  line[n * 4] = 0;
  return line;
}
