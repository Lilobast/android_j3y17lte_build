# Release checklist (LineageOS 18.1, Galaxy J3 2017)

Run all of it on the **signed release zip** itself (user build, SELinux enforcing), not on a test build:
test builds are permissive and hide SELinux problems (the front flash broke that way in 20261216).
Mark each line pass / fail / not tested, and keep the filled copy with the release notes.

## 1. Build
- [ ] Release log has no `FAILED:` and ends with `RELEASE_OK`
- [ ] `SHA256SUMS.txt` matches the zip and `boot.img`
- [ ] No private data: `build.prop` shows `ro.build.user=Lilobast`, host `build`, `release-keys`; no local paths or emails
- [ ] Release keys are not in the zip or any public repo

## 2. Install
- [ ] Clean install (wipe data) from TWRP: the installer prints `Detected: SM-J330…` and `script succeeded`
- [ ] Dirty install over the previous release (same keys) keeps apps and data
- [ ] First boot finishes in under 10 minutes; second boot is normal
- [ ] GApps helper zip installs after the ROM, if GApps are part of the release

## 3. System (adb: `getenforce`, `getprop`, `logcat`)
- [ ] `getenforce` = Enforcing
- [ ] No new `avc: denied` from init, HALs or system_server (`logcat -b all | grep avc`)
- [ ] No crashing or restarting services (`getprop | grep init.svc | grep -E "restarting|stopped"`, compare with the last release)
- [ ] No `FATAL EXCEPTION` / tombstones after 10 minutes of use
- [ ] Settings > About phone: the right model (SM-J330FN / SM-J330F / SM-J330G), Android 11, build date

## 4. Telephony (SIM inserted)
- [ ] SIM detected, PIN prompt works
- [ ] Mobile data (4G) works, APN present
- [ ] Outgoing and incoming call; both sides hear each other (earpiece and mic)
- [ ] Speakerphone during a call
- [ ] SMS send and receive
- [ ] Dual-SIM units: both slots, choose SIM for calls and data

## 5. Connectivity
- [ ] Wi-Fi connects (2.4 GHz), survives screen off
- [ ] Wi-Fi hotspot
- [ ] Bluetooth: pair, audio to a headset or speaker
- [ ] GPS fix outdoors (Maps or a GPS test app)
- [ ] NFC on, reads a tag or does a contactless payment test (not on the J330G)
- [ ] USB: file transfer (MTP), adb, charging

## 6. Audio
- [ ] Speaker: music and ringtone, volume steps up to the top without distortion
- [ ] Headphone jack: playback, plug/unplug switches output, headset mic
- [ ] Recorder: mic level is normal, voice not distorted, no crash
- [ ] Video recording has sound
- [ ] FM Radio (headphones as antenna): plays, seek finds stations, station name (RDS) shows, switch to speaker and back without a reboot. A buzz every ~2 s while on USB is charger noise, not a bug

## 7. Camera
- [ ] Rear and front preview, photo saved
- [ ] Video recording rear and front, plays back with sound
- [ ] Rear flash: on / auto / torch
- [ ] Front flash: on (photo) and torch
- [ ] Leave the camera app and reopen it 10 times: no stuck preview
- [ ] Flashlight tile (rear) and Front flash tile

## 8. Display, input, sensors
- [ ] Touch, rotation (accelerometer)
- [ ] Proximity turns the screen off during a call
- [ ] Brightness slider and auto-brightness off
- [ ] Notification shade and quick settings stay usable over a 1080p video
- [ ] Hardware keys: power, volume, home; navigation bar
- [ ] Vibration, notification LED (if present)

## 9. Media and apps
- [ ] 720p / 1080p video playback (YouTube or NewPipe), no lag
- [ ] Widevine / DRM content plays if needed (L3)
- [ ] Play Store / microG / F-Droid installs an app

## 10. Power
- [ ] Charging (charger and PC), charge level reaches 100 %
- [ ] Deep sleep: screen off overnight drains a few % at most
- [ ] Reboot to recovery and to system from the power menu

## 11. Publish
- [ ] Release notes list the changes and known issues
- [ ] GitHub release has the zip, `boot.img`, `SHA256SUMS.txt`
- [ ] XDA post updated (download links, changelog, credits)
