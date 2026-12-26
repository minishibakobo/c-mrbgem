#ifndef LIVE_ADAPTER_H
#define LIVE_ADAPTER_H
#include "live.h"

live_session_t *live_session_new(const char *model, const char *instructions);
const char *live_session_offer_json(live_session_t *session, const char *sdp);
const char *live_session_answer_sdp(live_session_t *session, int http_status, const char *json, size_t length);
const char *live_sent(void);
const char *live_event(void);
#endif
