Headless phone smoke tests of the web build (Chromium + SwiftShader WebGL, 412x892 touch).

    cd <web export dir> && python3 -m http.server 8099 --bind 127.0.0.1 &
    node tools/smoke/phone_smoke.js   # boots, taps PLAY TOGETHER, hosts, makes an invite
    node tools/smoke/party_smoke.js   # two pages connect over WebRTC with invite/answer codes and enter chapter 1

Paths to playwright-core and chromium at the top of each script are for the cloud machine these were written on.
