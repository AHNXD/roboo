# Video player

One widget plays every video in the app: `AppVideoPlayer`
(`lib/core/widgets/app_video_player.dart`, controls in `app_video_player_controls.dart`). It uses
the official `video_player` plugin with our own controls, and replaced Chewie on 2027-01-01.
The design comes from the guides in `AI Features/video/`, written from an earlier app.

| Used in | Source | Quality menu |
|---|---|---|
| Lesson page | Signed HLS | Yes |
| Course intro, homework videos | HLS | Yes |
| News and question videos | MP4 | No, there is only one |
| Saved lessons | MP4 on the phone | No, the saved one |

## Rules to keep

| Rule | Otherwise |
|---|---|
| Each quality opens its own playlist with a new controller; there is no "Auto" | Stripes when a running decoder changes resolution |
| Android: Impeller on OpenGL ES (`AndroidManifest.xml`) | Stripes on MediaTek phones: Bunny sends widths such as 428, 642 and 1282 (flutter#193551) |
| Android: `debugForceSurfaceProducerGlTextures` before `super.onCreate` (`MainActivity.kt`) | Black picture on some Huawei and Infinix phones (flutter#154068) |
| Android: `ScreenAwake` keeps the screen on | It turns off during a lesson |
| iOS: `.playback` audio session (`AppDelegate.swift`) | No sound with the silent switch on |
| Seek once, when the finger lifts | Dragging hangs the player |
| Every async step checks `_generation` | A slow load replaces a newer one |
| `url` changing means a renewed link to the **same** video; another video needs another key | It would start at the previous video's position |

## Behaviour

- Starts at 360p, or the last quality chosen (`preferredVideoHeight`, kept on the phone).
- On an error it reconnects every 3 seconds at the same position for a minute, then shows Retry.
- `onFailed` fires once per outage. The lesson page answers by fetching the course again, because
  links are signed for two hours; the player carries on with the new link.
- It pauses when another page covers it or the app is hidden, and carries on afterwards.
- A video that reaches its end is marked watched, as before.

## Changed from the guides

These bugs, listed in the guides' `gotchas.md`, were not copied: no autoplay after a failed first
load, speed lost on Retry, endless reconnecting, playing in the background or under another page,
and an uncaught failed seek. Two choices differ: fullscreen follows the video's shape (homework
clips are often filmed upright), and the app is not locked to portrait.

## Saved lessons (offline)

The backend side is live since 2027-01-01 (`docs/mobile-api-update-2027-01.md`). A lesson whose
`download_options` is empty shows nothing of it. A `429` is waited out for its `Retry-After` and does
not count as a refusal.

Code: `lib/core/video/` (cipher, key, download, local server) and
`lib/features/app/saved-lessons/` (files on disk, cubit, screens).

| Rule | Otherwise |
|---|---|
| Ask for a fresh link on every start and resume; never store it | Links expire, and a stored link is a shareable one |
| The files are the only record: `<app support>/offline_lessons/<userId>/<lessonId>.json` + `.rbv` | A list kept elsewhere drifts from what is really on the phone |
| A file is whole when its length is 32 + the MP4 size | A cut download would be offered for playing |
| Files are AES-256-CTR, with a device key in secure storage and a nonce per file | The MP4 could be copied off the phone |
| Play through `SavedVideoServer` on `127.0.0.1`, never by writing a decrypted file | A plain copy would be left on disk |
| Cleartext HTTP is allowed for `127.0.0.1` only (`network_security_config.xml`, `NSAllowsLocalNetworking`) | Saved lessons do not open, or the whole app accepts HTTP |
| Download and encryption run in an isolate, one lesson at a time | The screen stutters during a download |
| The lesson page decides once per lesson whether to play the saved copy; after that only the student switches, or a lost connection | The video restarts when its download finishes |
| A failed stream refreshes its links before the saved copy takes over | An expired link puts a student who chose online back on a low quality |

- One quality is saved per lesson. Losing the connection keeps what was received and carries on by
  itself; a refusal by the server stops after four attempts without progress.
- `offline_until` (optional) is renewed when the phone is online in its last 7 days. After it the
  file stays but needs the internet once before it plays.
- Logging out stops downloads and keeps the files. They show again only for the same account.
- Downloads carry on only while the system lets the app run; there is no background service.
