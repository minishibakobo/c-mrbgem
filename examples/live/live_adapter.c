#include "live_adapter.h"

#include <string.h>

static char sent[LIVE_MAX_JSON_BYTES + 1];
static char event[LIVE_MAX_JSON_BYTES + 1];
static char out[LIVE_MAX_JSON_BYTES + 1];

static int keep(char *to, const char *json, size_t length) {
  if (length > LIVE_MAX_JSON_BYTES)
    return 1;
  memcpy(to, json, length);
  to[length] = 0;
  return 0;
}

static int on_send(void *context, const char *json, size_t length) {
  (void)context;
  return keep(sent, json, length);
}

static void on_event(void *context, const char *type, const char *json, size_t length) {
  (void)context;
  (void)type;
  keep(event, json, length);
}

live_session_t *live_session_new(const char *model, const char *instructions) {
  live_config_t config = {0};
  live_session_t *session = NULL;
  config.model = model[0] ? model : NULL;
  config.instructions = instructions[0] ? instructions : NULL;
  config.send = on_send;
  config.on_event = on_event;
  live_session_create(&config, &session);
  return session;
}

const char *live_session_offer_json(live_session_t *session, const char *sdp) {
  return live_session_offer(session, sdp, out, sizeof out) == LIVE_OK ? out : NULL;
}

const char *live_session_answer_sdp(live_session_t *session, int http_status, const char *json, size_t length) {
  return live_session_answer(session, http_status, json, length, out, sizeof out) == LIVE_OK ? out : NULL;
}

const char *live_sent(void) { return sent; }
const char *live_event(void) { return event; }
