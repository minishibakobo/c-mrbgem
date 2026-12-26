answer = '{"session":{"id":"opaque-42"},"transport":{"type":"webrtc","sdp":"v=0 answer"}}'
started = '{"type":"session.started","session":{"id":"opaque-42","status":"active"}}'

session = Live.session_new("", "Be brief.")
puts Live.session_state(session) == Live::NEW
puts Live.session_offer_json(session, "v=0 offer").include?("Be brief.")
puts Live.session_answer_sdp(session, 201, answer, answer.size)
puts Live.session_receive(session, started, started.size) == Live::OK
puts Live.session_state(session) == Live::ACTIVE
puts Live.session_id(session)
puts Live.event == started
puts Live.session_mute(session, true) == Live::OK
puts Live.sent.include?("mute")
puts Live.session_commentary(session, "") == Live::OK
puts Live.session_transport_closed(session) == Live::OK
puts Live.session_state(session) == Live::CLOSED
puts Live.session_destroy(session) == Live::OK
