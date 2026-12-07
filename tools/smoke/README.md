Headless phone smoke tests of the web build (Chromium + SwiftShader WebGL, 412x892 touch).

    cd <web export dir> && python3 -m http.server 8099 --bind 127.0.0.1 &
    node tools/smoke/phone_smoke.js   # boots, taps PLAY TOGETHER, hosts, makes an invite
    node tools/smoke/party_smoke.js   # two pages connect over WebRTC with invite/answer codes and enter chapter 1

Paths to playwright-core and chromium at the top of each script are for the cloud machine these were written on.

Newer checks (same setup; serve the web build on 8099 first):

    node tools/smoke/mqtt_test_broker.js &     # local MQTT-over-WebSocket broker on :9001 (npm i aedes ws)
    node tools/smoke/party_relay_smoke.js      # two phones: host, wrong code, right code, START, both enter chapter 1
    node tools/smoke/audio_smoke.js            # taps the audio output; "maxpeak" must be > 0 (catches a silent build)
    node tools/smoke/loader_smoke.js           # throttled download; the loading bar must never go backwards

party_smoke.js and phone_smoke.js are from the old WebRTC invite-code flow and are kept for reference.
