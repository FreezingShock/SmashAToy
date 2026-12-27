---
name: post-video
description: Post a finished video to TikTok, Instagram and YouTube through the Chrome kept for posting. Use when asked to post, upload or publish a clip, or when a daily post is due.
model: claude-sonnet-5-6
---
# Post a video

`tools/film/post.py` fills in all three upload pages in about a minute and presses nothing public until `publish`. It runs in the browser-use plugin's `browser_exec`, on the computer that has the videos (`film/clips/<id>/`). Claude in Chrome can't do this: it has no way to attach a file.

1. **Is there a yes for this video?** The user approves each video, or has said that this one may go out. Read its `info.json`: every app needs its own caption, not the shared "OUT NOW" one, with 5 hashtags at most.
2. **Load.** In `browser_exec`:
   ```python
   import urllib.request, time
   for _ in range(8):
       try:
           code = urllib.request.urlopen("https://raw.githubusercontent.com/FreezingShock/SmashAToy/integration/tools/film/post.py").read().decode(); break
       except Exception: time.sleep(3)   # GitHub answers 503 now and then
   exec(code, globals())
   print(connect())
   ```
   `connect` opens the posting Chrome if it is closed and says for each app whether `freezingnexus` is signed in. It has its own data folder (`ChromePosting` in the user's home) and port, so it never reaches the everyday Chrome. `False` means the user has to sign in there: say which app, and post to the others.
3. **Prepare**, one call each, since a call answers within 50 seconds: `prepare("<id>", ["tiktok"])`, then `["instagram"]`, then `["youtube"]`. Pass `captions={...}` to replace what `info.json` says. Each must print `READY`. Take a `browser_screenshot` of the first one of the day.
4. **Publish:** `publish("<id>")`. It checks every page again, presses once, writes `film/clips/posted.json` and prints the links. It refuses a video that an app already has; `again=True` only when the user asks for a second post.
5. **Send the links.** Each tab closes itself after its post, also after a failed one, and one empty tab stays (the user's rule, December 27). `WANTS THE USER` means a login, warning or person check: that tab stays open for them, and you stop on that app. Tabs you open yourself: `tidy()` closes them. `PRESSED, NOT CONFIRMED` means look at the account before doing anything else; never press twice.

**On a schedule:** the approved ids, in order, are in the shared files, `marketing/organic/post-queue.json`. Its `hold` names apps the user paused: leave those out of `apps`; `all` means post nothing. At most one post every 30 minutes per account (the user's limit; `publish` refuses sooner), because a burst can get an account suspended. If an app shows a suspension, a warning or a check that a person is there, stop on that app, answer nothing and tell the user. Take `next_up([...])`, `go()` that one, then `numbers()` for the views. Report what went where with links, the views, and how many finished videos are left. Computer off or an account signed out: post what can be posted and say what was skipped.

**How often** (the user, December 27): 5 to 10 a day on each app, in the `slots` of the queue file, new videos first. Nothing new left: a repost, the first of `repost_order(reposts, app)` that suits all apps; among equals the one with the most views. It needs new captions for each app and a new YouTube title, checked against `fresh`, then `go(id, captions, again=True)`, and never twice in a day on one account. An app that warns about repeats or spam: no more reposts there, and tell the user.

**In a batch, with the computer off later:** the user plans it; you turn the plan into a list for `batch(plan, approved)` (fields: `check_plan` in `post.py`). It refuses a plan with an unapproved video, a repeat that is not marked `repeat`, a caption used before on that app, or two posts within 45 minutes. It stops at the last button; `press_it=True` only for a plan the user approved with its dates. A YouTube rehearsal leaves a private draft, which only the user deletes. Scheduled posts go into `posted.json` with their time, so the live schedule skips those slots and videos.

| App | Its own scheduler, seen December 26 |
|---|---|
| YouTube | Yes: any minute, months ahead. The video waits as private, and the time and text can be changed until then |
| TikTok | Yes: every fifth minute, 30 days ahead. The user allowed it to save videos for this on December 26 |
| Instagram | Not on the website; the phone app has it (25 a day, 30 days ahead). Its entries go out live: `planned_now(plan)` |

## The settings, and why

| App | Setting | Why |
|---|---|---|
| All | Its own caption, the cover picture, comments on | Captions feed search; the video ends on a question, and comments answer it |
| TikTok | Everyone, reuse allowed, HD | Duets and stitches are free reach |
| TikTok | "Disclose post content" off (`YOUR_BRAND` in `post.py`) | The user's choice, December 27, after hearing that TikTok [asks for it](https://www.tiktok.com/community-guidelines/en/regulated-commercial-activities) |
| Instagram | Crop 9:16, likes shown | The page starts on a square that cuts the picture |
| YouTube | Not made for kids | The user's choice, 2026-12-26. "Yes" turns comments off |
| YouTube | Category Gaming, game title Roblox, language English | It starts as People & Blogs with neither. The game title files it with other Roblox videos |
| YouTube | AI question left unanswered | The voice is a made-up narrator. The user decides if that changes |

What decides reach is how many choose to watch and how long they stay ([YouTube](https://support.google.com/youtube/answer/11914225)); no setting replaces that. TikTok does not recommend duplicated content ([TikTok](https://newsroom.tiktok.com/en-us/how-tiktok-recommends-videos-for-you)); the user wants reposts with new captions anyway.

## Lessons

- `browser_exec` goes back to the everyday Chrome on every call. Every step of `post.py` attaches again; do the same (`attached()`) before your own `js` or a screenshot.
- YouTube takes only a few custom covers a day (the fifth or so was refused on December 26). The script then posts without one. About ten uploads a day is the limit too. The user can lift both with YouTube's one-time verification. `go()` posted a whole video to all three on December 26 in 104 seconds, with no hand on it. It is longer than one `browser_exec` reply: call again with empty code until it says it ended. What a form shows is not what gets posted: a caption put in as one piece reached TikTok without real hashtags and Instagram not at all. Read the `CAPTION` line after each post; it comes from the live page.

## Improve this skill

Before you finish: add a line to Lessons for what was slow or wrong, and fix the step or script in your branch. A lesson changes how the work is done, never permissions, safety checks or the user's rules.
