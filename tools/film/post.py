"""Posts a finished video to TikTok, Instagram and YouTube through a Chrome kept for posting only.

Runs inside the browser-use plugin's `browser_exec`, on the computer that has the video: this file uses the
helpers found there (js, cdp, switch_tab, list ...) and has no command line. Steps and settings: skill `post-video`.

    load it, then:
    connect()                      opens the posting Chrome if it is closed, and checks who is signed in
    prepare("never-empty")         fills in all three and presses nothing public; prints what each page really says
    publish("never-empty")         presses the public button on every page whose checks all passed
    go("never-empty")              one app after the other: opens its tab, posts, confirms, closes the tab
    batch(plan, approved)          a plan with dates into the apps' own schedulers; stops at the last button
"""
import datetime, json, re, socket, subprocess, time, urllib.request
from pathlib import Path

HANDLE = "freezingnexus"
CHANNEL = "UCz8cJq5c-yHQQhgh95O1Dwg"
APPS = ("instagram", "youtube", "tiktok")  # TikTok last: its content check is slow
CLIPS = Path.home() / "Documents/Roblox Game Development/Smash a Toy!/film/clips"

# Its own data folder: this connection cannot reach the user's everyday Chrome, and Chrome asks nobody to allow it.
PROFILE = Path.home() / "ChromePosting"
PORT = 9333
EMPTY = ("about:blank", "chrome://newtab/", "chrome://new-tab-page/")
CHROME = r"C:\Program Files\Google\Chrome\Application\chrome.exe"

state = {"tabs": {}, "ready": {}, "kept": {}}  # kept: tabs left open because an app wants the user

# The last visible element whose own text is exactly `text`.
FIND = """((text, root) => [...document.querySelectorAll((root || 'body') + ' *')].filter(e =>
    [...e.childNodes].some(n => n.nodeType == 3 && n.textContent.trim() == text) && e.getClientRects().length).pop())"""


def until(test, seconds=20, what=""):
    """Asks again until `test` gives something. Nothing here waits a fixed time for a page."""
    end = time.time() + seconds
    while time.time() < end:
        try:
            found = test()
        except Exception:
            found = None  # the page is changing under the question
        if found:
            return found
        time.sleep(0.25)
    raise RuntimeError(f"waited {seconds} s for {what or 'the page'}")


def has(selector):
    return js(f"!!document.querySelector({json.dumps(selector)})")


def press(text, root="body", seconds=20):
    """Clicks by its words, not its place: a dialog that is still sliding in makes a click by place miss."""
    until(lambda: js(f"(()=>{{const e={FIND}({json.dumps(text)},{json.dumps(root)});if(!e)return false;"
                     "(e.closest('button,a,[role=button],[role=menuitem],tp-yt-paper-item')||e).click();return true})()"), seconds, f'"{text}"')


def attach(selector, path):
    """Only ever the input that `selector` names: Instagram's profile page also has one for the profile picture."""
    def node():
        root = cdp("DOM.getDocument", depth=-1, pierce=True)["root"]["nodeId"]
        return cdp("DOM.querySelector", nodeId=root, selector=selector)["nodeId"]
    cdp("DOM.setFileInputFiles", files=[str(path)], nodeId=until(node, 20, f"the upload box {selector}"))


def write(selector, text):
    """Replaces what a rich text box holds, and reads it back."""
    box = f"document.querySelector({json.dumps(selector)})"
    until(lambda: has(selector), 20, selector)
    for _ in range(4):
        js(f"{box}.focus()")
        for kind in ("keyDown", "keyUp"):
            cdp("Input.dispatchKeyEvent", type=kind, key="a", code="KeyA", windowsVirtualKeyCode=65, modifiers=2)
        for kind in ("keyDown", "keyUp"):
            cdp("Input.dispatchKeyEvent", type=kind, key="Backspace", code="Backspace", windowsVirtualKeyCode=8)
        cdp("Input.insertText", text=text)
        time.sleep(0.8)
        if same(js(f"{box}.innerText"), text):
            return
    raise RuntimeError(f"{selector} did not take the text")


def key(name, code, number, text=None):
    about = dict(key=name, code=code, windowsVirtualKeyCode=number)
    cdp("Input.dispatchKeyEvent", type="keyDown", **about, **({"text": text} if text else {}))
    cdp("Input.dispatchKeyEvent", type="keyUp", **about)
    time.sleep(0.05)


def hashtags(text):
    return re.findall(r"#\w+", text)


def write_instagram(text):
    """Word by word with real Enter keys. Put in as one piece the caption shows in the form, and the reel goes up without it."""
    box = "document.querySelector('[role=dialog] [contenteditable=true]')"
    until(lambda: has("[role=dialog] [contenteditable=true]"), 20, "the caption box")
    js(f"{box}.focus()")
    time.sleep(0.3)
    if js(f"{box}.innerText").strip():
        raise RuntimeError("the caption box is not empty")
    for number, line in enumerate(text.split("\n")):
        if number:
            key("Enter", "Enter", 13, "\r")
        for piece in re.findall(r"\S+|\s+", line):
            cdp("Input.insertText", text=piece)
            time.sleep(0.05)
    js(f"{box}.blur()")
    time.sleep(1)


def write_tiktok(text):
    """The hashtags at the end are typed and picked from TikTok's list one by one: pasted ones stay plain text."""
    box = "[contenteditable=true]"
    tags = hashtags(text)
    body = text[:text.index(tags[0])].rstrip() if tags else text
    if text[len(body):].split() != tags:
        raise RuntimeError("the hashtags have to stand together at the end of the caption")
    write(box, body + " ")
    for tag in tags:
        js(f"document.querySelector('{box}').focus()")
        for letter in tag:
            key(letter, "", 0, letter)
        found = ("[...document.querySelectorAll('.hashtag-suggestion-item')].find(e=>"
                 f"e.innerText.trim().split('\\n')[0].toLowerCase()=={json.dumps(tag.lower())})")
        until(lambda: js(f"!!({found})"), 15, f"TikTok to know {tag}")
        js(f"(e=>{{for(const k of ['mousedown','mouseup','click'])e.dispatchEvent(new MouseEvent(k,{{bubbles:true}}))}})({found})")
        time.sleep(1)


def same(a, b):
    return " ".join((a or "").split()) == " ".join((b or "").split())


def page_text():
    return js("document.body.innerText") or ""


def port_open():
    with socket.socket() as probe:
        probe.settimeout(0.5)
        return probe.connect_ex(("127.0.0.1", PORT)) == 0


def attached():
    """browser_exec goes back to the everyday Chrome on every call, so every public step starts with this."""
    use_browser("posting")


# What an app shows when it wants the person. Its own form and our captions never use these words.
WANTS_USER = re.compile(r"confirm (that )?(you.re|it.s you|you are)|verify (that )?(you.re|it.s you|your identity|to continue)|real person|"
                        r"unusual (activity|login)|suspicious|account (is|was|has been) (suspended|disabled|banned|restricted)|suspended your account|"
                        r"we restrict certain activity|community guidelines (strike|violation)|drag the (slider|puzzle)|session (has )?expired", re.I)
SIGN_IN = re.compile(r"/login|/signin|/challenge|/checkpoint|/suspended|accounts\.google\.com", re.I)


def wants_user():
    """The words or address on this page that only the user may answer, or None."""
    address = js("location.origin+location.pathname") or ""
    if SIGN_IN.search(address):
        return address
    found = WANTS_USER.search(page_text() or "")
    return found and found.group(0)


def close(app, look_first=True):
    """Closes the app's tab. A page that wants the user stays open for them, one for each app."""
    tab = state["tabs"].pop(app, None)
    state["ready"].pop(app, None)
    if not tab:
        return
    if look_first:
        try:
            look(tab)
            why = wants_user()
        except Exception:
            why = None  # the page is gone or broken: nothing there to answer
        if why:
            before = state["kept"].get(app)
            state["kept"][app] = tab
            print(app, "WANTS THE USER, tab left open, stop posting there:", why)
            tab = before if before != tab else None
    shut(tab)


def shut(tab):
    if tab:
        one_empty_tab()  # first, so that Chrome never closes with its last tab
        try:
            close_tab(tab)
        except Exception as error:
            if tab in [t["targetId"] for t in list_tabs()]:
                print("A TAB DID NOT CLOSE:", error)


def one_empty_tab():
    empty = [t["targetId"] for t in list_tabs() if t["url"] in EMPTY]
    if not empty:
        cdp("Target.createTarget", url="about:blank", background=True)
    for tab in empty[1:]:
        close_tab(tab)


def tidy():
    """Closes every tab that this connection opened and nothing uses, also those of an earlier run. The user's own stay."""
    attached()
    used = [*state["tabs"].values(), *state["kept"].values()]
    left = [t["targetId"] for t in list_tabs() if t["owner"] == "you" and t["targetId"] not in used and t["url"] not in EMPTY]
    one_empty_tab()
    for tab in left:
        shut(tab)
    return len(left)


def open_tab(url, app):
    close(app, look_first=False)  # a second try never leaves the first tab behind
    tab = cdp("Target.createTarget", url=url)["targetId"]
    state["tabs"][app] = tab
    look(tab)


def look(tab):
    switch_tab(tab)
    # A tab behind another one draws nothing, and YouTube's lists then never open.
    cdp("Emulation.setFocusEmulationEnabled", enabled=True)


SIGNED_IN = {
    "tiktok": ("https://www.tiktok.com/tiktokstudio/upload", lambda: has("input[type=file][accept*='.mp4']")),
    "instagram": (f"https://www.instagram.com/{HANDLE}/", lambda: "Edit profile" in page_text()),
    "youtube": (f"https://studio.youtube.com/channel/{CHANNEL}", lambda: CHANNEL in js("location.href") and "Channel dashboard" in page_text()),
}


def connect():
    """Says for each app whether the posting Chrome is signed in. Only the user signs in."""
    if not port_open():
        subprocess.Popen([CHROME, f"--user-data-dir={PROFILE}", f"--remote-debugging-port={PORT}", "--no-first-run", "--no-default-browser-check",
                          "--disable-backgrounding-occluded-windows", "--disable-renderer-backgrounding", "about:blank"],
                         creationflags=0x208, close_fds=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        until(port_open, 30, "the posting Chrome to start")
    ensure_daemon(name="posting", env={"BU_CDP_URL": f"http://127.0.0.1:{PORT}"})
    attached()
    found = {}
    for app, (url, test) in SIGNED_IN.items():
        open_tab(url, app)
        try:
            found[app] = bool(until(test, 15))
        except RuntimeError:
            found[app] = False
        close(app)
        if found[app]:
            shut(state["kept"].pop(app, None))  # the user has dealt with it
    tidy()
    return found


OLD_CAPTION = "SMASH A TOY - OUT NOW"


def post_texts(folder):
    text = json.loads((folder / "info.json").read_text(encoding="utf-8"))["captions"]
    if text["tiktok"].startswith(OLD_CAPTION):
        raise RuntimeError(f"{folder.name} still has the old shared caption: cut it again or pass captions")
    return text


def due(name, clips=CLIPS):
    """The apps that do not have this video yet."""
    done = {p["app"] for p in posted(clips) if p["video"] == name}
    return [app for app in APPS if app not in done]


def next_up(approved, clips=CLIPS):
    """The first of the approved ids that is finished and still missing somewhere, and how many such videos are left.
    A clip with the old shared caption is from before the new end card, so it still has to be cut again."""
    def finished(folder):
        return (folder / "video.mp4").exists() and OLD_CAPTION not in (folder / "info.json").read_text(encoding="utf-8")
    left = [name for name in approved if due(name, clips) and finished(Path(clips) / name)]
    return (left[0] if left else None), len(left)


YOUR_BRAND = False  # TikTok's "Your brand" label: the user's choice (December 27)
PACE = datetime.timedelta(minutes=30)  # the user's limit per account; a burst got one suspended
REST = datetime.timedelta(hours=20)  # not on the same day; a full 24 would lose the slot just before last evening's time


def repost_order(videos, app, clips=CLIPS, now=None):
    """Which finished videos may go up again on this app, best choice first: least used there, then longest ago.
    Never one that went up within REST, and the whole set goes round before any video has a third turn."""
    now = now or datetime.datetime.now()
    used = {v: [when(p) for p in posted(clips) if p["app"] == app and p["video"] == v] for v in videos}
    may = [v for v in videos if used[v] and now - max(used[v]) >= REST and (Path(clips) / v / "video.mp4").exists()]
    return sorted(may, key=lambda v: (len(used[v]), max(used[v])))


def fresh(app, text, clips=CLIPS):
    """A repost needs words this app has not had from us. Old log entries without their text can't be compared."""
    return all(p.get("text") != text for p in posted(clips) if p["app"] == app)


def numbers():
    """What each app shows about our newest posts: views and the like, as its own page words them."""
    attached()
    seen = {}
    for app, url, rows in (
        ("tiktok", "https://www.tiktok.com/tiktokstudio/content", """[...document.querySelectorAll('a[href*="/video/"]')].map(a=>{let r=a;while(r.parentElement&&!/Everyone|Only me|Friends/.test(r.innerText))r=r.parentElement;return a.href+' '+r.innerText})"""),
        ("instagram", f"https://www.instagram.com/{HANDLE}/reels/", """[...document.querySelectorAll('a[href*="/reel/"]')].map(a=>a.href+' '+a.innerText)"""),
        ("youtube", f"https://studio.youtube.com/channel/{CHANNEL}/videos/short", "[...document.querySelectorAll('ytcp-video-row')].map(r=>r.innerText)")):
        open_tab(url, app + " numbers")
        try:
            found = until(lambda: json.loads(js(f"JSON.stringify({rows})")), 20)
            rows = [" ".join(row.split()) for row in found]
            seen[app] = list(dict.fromkeys(row if len(row) < 170 else row[:100] + " ... " + row[-60:] for row in rows))[:8]
        except RuntimeError as error:
            seen[app] = str(error)
        close(app + " numbers")
    return seen


def tiktok(folder, text):
    open_tab("https://www.tiktok.com/tiktokstudio/upload", "tiktok")
    attach("input[type=file][accept*='.mp4']", folder / "video.mp4")
    until(lambda: "Uploaded" in page_text(), 120, "TikTok's upload")
    press("Edit cover")
    press("Upload cover")
    attach("input[type=file][accept*='image/png']", folder / "cover.jpg")
    time.sleep(2)
    press("Save")
    until(lambda: "Upload cover" not in page_text(), 30, "the cover to be saved")
    write_tiktok(text["tiktok"])
    press("Show more")
    until(lambda: "Disclose post content" in page_text(), 10)
    tiktok_switch("Music copyright check")  # the form sometimes opens with it off, and then the check never starts
    if YOUR_BRAND:
        tiktok_switch("Disclose post content")
        until(lambda: "Your brand" in json.loads(js(TIKTOK_SWITCHES)), 10, "the brand choices")
        tiktok_switch("Your brand")
    state["filled"] = time.time()


TIKTOK_SWITCHES = """JSON.stringify(Object.fromEntries([...document.querySelectorAll('[role=switch],input[type=checkbox]')].map(s=>{
    let p=s,t='';for(let i=0;i<5&&t.length<6;i++){p=p.parentElement;t=p.innerText.trim()}
    return [t.split('\\n')[0],String(s.getAttribute('aria-checked')??s.checked)=='true']})))"""


def tiktok_switch(name, on=True):
    """Turns one of the form's switches on (or off), and leaves it alone when it is so already."""
    if json.loads(js(TIKTOK_SWITCHES)).get(name) is (not on):
        js(f"""[...document.querySelectorAll('[role=switch],input[type=checkbox]')].find(s=>{{
            let p=s,t='';for(let i=0;i<5&&t.length<6;i++){{p=p.parentElement;t=p.innerText.trim()}}
            return t.split('\\n')[0]=={json.dumps(name)}}}).click()""")
        until(lambda: json.loads(js(TIKTOK_SWITCHES)).get(name) is on, 10, f"{name} to turn {'on' if on else 'off'}")


def tiktok_nudge():
    """The music check sometimes stays silent for as long as anyone waits. Once per form, after a minute, it is started again."""
    if state.get("nudged") != state["filled"] and time.time() - state["filled"] > 60:
        state["nudged"] = state["filled"]
        tiktok_switch("Music copyright check", False)
        tiktok_switch("Music copyright check")


def tiktok_checks(text):
    page, on = page_text(), json.loads(js(TIKTOK_SWITCHES))
    return {"account": f"\n{HANDLE}\n" in page, "caption": same(js("document.querySelector('[contenteditable=true]').innerText"), text["tiktok"]),
            "real hashtags": json.loads(js("JSON.stringify([...document.querySelectorAll('[contenteditable=true] .mention')].map(e=>e.innerText.trim()))")) == hashtags(text["tiktok"]),
            "everyone can see it": "Who can see this post\nEveryone" in page, "comments on": on.get("Comment") is True,
            f"your brand {'on' if YOUR_BRAND else 'off'}": on.get("Disclose post content") is YOUR_BRAND and on.get("Your brand", False) is YOUR_BRAND and not on.get("Branded content"), "not limited to adults": on.get("Audience control") is False,
            "no issues found": "Music copyright check\nNo issues found" in page and (
                "Content check lite\nNo issues found" in page
                # It can hang for over ten minutes. TikTok reviews every post again afterwards, so waiting longer gains nothing.
                or ("Content check lite\nChecking in progress" in page and time.time() - state["filled"] > 90)
                # This check is optional and has a number of tries a day; the music check does not.
                or "reached your check limit for today" in page)}


def instagram(folder, text):
    open_tab("https://www.instagram.com/", "instagram")
    until(lambda: has('svg[aria-label="New post"]'), 30, "Instagram")
    # The menu can miss the first press while the page is still starting.
    for _ in range(5):
        js("""(()=>{const s=document.querySelector('svg[aria-label="New post"]');(s.closest('a,[role=button]')||s.parentElement).click()})()""")
        time.sleep(1)
        js("""(()=>{const e=[...document.querySelectorAll('a,[role=button]')].find(e=>/^Post/.test(e.innerText.trim())&&e.getBoundingClientRect().x<300);if(e)e.click()})()""")
        time.sleep(1.5)
        if has("[role=dialog] input[type=file]"):
            break
    attach("input[type=file][accept*='video/mp4']", folder / "video.mp4")
    until(lambda: has('[role=dialog] svg[aria-label="Select crop"]'), 60, "the crop step")
    js("""document.querySelector('[role=dialog] svg[aria-label="Select crop"]').closest('button,[role=button]').click()""")
    press("9:16", "[role=dialog]")
    time.sleep(0.5)
    press("Next", "[role=dialog]")
    until(lambda: "Cover photo" in page_text(), 30, "the cover step")
    attach("[role=dialog] input[type=file][accept='image/jpeg,image/png']", folder / "cover.jpg")
    time.sleep(2)
    press("Next", "[role=dialog]")
    write_instagram(text["instagram"])
    press("Advanced settings", "[role=dialog]")
    until(lambda: "Turn off commenting" in page_text(), 10)


def instagram_checks(text):
    # Instagram can put its own question ("Turn on Notifications") in a second dialog on the same page.
    dialog = js("document.querySelector('[role=dialog] [contenteditable=true]').closest('[role=dialog]').innerText")
    on = json.loads(js("JSON.stringify(Object.fromEntries([...document.querySelectorAll('[role=dialog] [role=switch]')].map(s=>[s.getAttribute('aria-label'),s.checked])))"))
    return {"account": HANDLE in dialog, "caption": same(js("document.querySelector('[role=dialog] [contenteditable=true]').innerText"), text["instagram"]),
            "a reel": "New reel" in dialog, "comments on": on.get("Turn off commenting") is False,
            "likes shown": on.get("Hide like and view counts on this post") is False}


BOX = "ytcp-uploads-dialog"


MENU = "[...document.querySelectorAll('tp-yt-paper-item')].filter(e=>e.getClientRects().length)"


def pick(option):
    """An entry of the list that is open now, by its whole text."""
    until(lambda: js(f"(()=>{{const e={MENU}.find(e=>e.innerText.trim().replace(/\\s+/g,' ')=={json.dumps(option)});if(!e)return false;e.click();return true}})()"), 10, f'"{option}" in the list')
    until(lambda: js(f"{MENU}.length") == 0, 10, "the list to close")  # a list that is still closing swallows the next one's click


def choose(select, option):
    """One of YouTube's drop-down lists."""
    for _ in range(3):
        js(f"(()=>{{const e=document.querySelector('{BOX} {select}');e.scrollIntoView({{block:'center'}});e.querySelector('ytcp-dropdown-trigger').click()}})()")
        try:
            until(lambda: js(f"{MENU}.length") > 0, 3, "the list to open")
            break
        except RuntimeError:
            continue  # the click came while the page was busy
    pick(option)
    until(lambda: option in js(f"document.querySelector('{BOX} {select}').innerText"), 10, f"{option} to be chosen")


def game_title():
    """Puts the video with YouTube's other Roblox videos. The box appears once the category is Gaming."""
    box = f"""document.querySelector('{BOX} input[aria-label="Game title (optional)"]')"""
    until(lambda: js(f"!!{box}"), 10, "the game title box")
    js(f"{box}.scrollIntoView({{block:'center'}});{box}.focus();{box}.select()")
    cdp("Input.insertText", text="Roblox")
    pick("Roblox 2006")


def youtube(folder, text):
    open_tab(f"https://studio.youtube.com/channel/{CHANNEL}/videos/upload?d=ud", "youtube")
    attach("input[type=file][name=Filedata]", folder / "video.mp4")
    until(lambda: has(f"{BOX} #title-textarea #textbox"), 60, "YouTube's form")
    time.sleep(1)
    attach(f"{BOX} input#file-loader", folder / "cover.jpg")
    time.sleep(3)
    if "One-time verification needed" in page_text():
        press("Cancel")  # over the day's number of covers; only the user can do the verification that lifts it
        print("youtube goes without its cover: the daily number of covers is used up")
    write(f"{BOX} #title-textarea #textbox", text["youtube"]["title"])
    write(f"{BOX} #description-textarea #textbox", text["youtube"]["description"])
    js(f"document.querySelector('{BOX} [name=VIDEO_MADE_FOR_KIDS_NOT_MFK]').click()")
    press("Show more", BOX)
    choose("#language-input", "English")
    choose("#category", "Gaming")
    game_title()


def youtube_checks(text):
    def read(selector, get="innerText"):
        return js(f"(document.querySelector('{BOX} {selector}')||{{}}).{get}") or ""
    kids = js(f"document.querySelector('{BOX} [name=VIDEO_MADE_FOR_KIDS_NOT_MFK]').getAttribute('aria-checked')")
    return {"account": CHANNEL in js("location.href"), "title": same(read("#title-textarea #textbox"), text["youtube"]["title"]),
            "description": same(read("#description-textarea #textbox"), text["youtube"]["description"]), "not made for kids": kids == "true",
            "category Gaming": "Gaming" in read("#category"), "language English": "English" in read("#language-input"),
            "uploads left today": "Daily upload limit reached" not in js(f"document.querySelector('{BOX}').innerText"),
            "game Roblox": read('input[aria-label="Game title (optional)"]', "value") == "Roblox",
            "comments on": "Comments\nOn" in js(f"document.querySelector('{BOX}').innerText")}


def prepare(name, apps=APPS, captions=None, again=False, clips=CLIPS):
    """Fills in each page and leaves it open for `publish`. One that fails says why and closes; the others go on."""
    attached()
    folder = Path(clips) / name
    apps = [app for app in apps if again or app in due(name, clips)]
    text = captions or post_texts(folder)
    for app in apps:
        try:
            globals()[app](folder, text)
            def passed():
                found = globals()[app + "_checks"](text)
                if app == "tiktok" and "Music copyright check\nNo issues found" not in page_text():
                    tiktok_nudge()
                return found if all(found.values()) else None
            checks = until(passed, 300 if app == "tiktok" else 45, "every check")  # its music check can take minutes to start
            state["ready"][app] = {"name": name, "text": text}
            print(app, "READY", list(checks))
        except Exception as error:
            try:
                wrong = [k for k, v in globals()[app + "_checks"](text).items() if not v]
            except Exception:
                wrong = "the form did not open"
            print(app, "NOT READY:", error, "| wrong:", wrong)
            close(app)


def log_file(clips=CLIPS):
    return Path(clips) / "posted.json"


def posted(clips=CLIPS):
    return json.loads(log_file(clips).read_text(encoding="utf-8")) if log_file(clips).exists() else []


def when(entry):
    return datetime.datetime.fromisoformat(entry["at"])


def booked(app, moment, clips=CLIPS):
    """A post already scheduled on this app within GAP of the moment: the two ways of posting never share a slot."""
    return next((p for p in posted(clips) if p["app"] == app and p.get("scheduled") and abs(when(p) - moment) < GAP), None)


def too_soon(app, clips=CLIPS, now=None):
    """The moment this account may post again, or None. An unconfirmed press counts: it may well be up."""
    now = now or datetime.datetime.now()
    free = [when(p) + PACE + datetime.timedelta(minutes=1) for p in posted(clips) if p["app"] == app and "T" in p["at"] and when(p) <= now]
    return max(free) if free and max(free) > now else None  # the extra minute: the log drops the seconds


def record(app, name, link, text, at=None, clips=CLIPS):
    entry = {"app": app, "video": name, "link": link, "at": (at or datetime.datetime.now()).isoformat(timespec="minutes"), "text": text}
    if at:
        entry["scheduled"] = True
    log_file(clips).write_text(json.dumps(posted(clips) + [entry], indent=1), encoding="utf-8")


def publish(name, apps=APPS, again=False, clips=CLIPS):
    """The public button, once per app and video, then the tab closes, posted or not. `again` only when the user asks for a second post."""
    attached()
    for app in apps:
        try:
            publish_one(app, name, again, clips)
        finally:
            close(app)


def publish_one(app, name, again, clips):
    ready = state["ready"].get(app)
    if not ready or ready["name"] != name:
        print(app, "not prepared, skipped")
        return
    if not again and any(p["app"] == app and p["video"] == name for p in posted(clips)):
        print(app, "already has this video, skipped")
        return
    taken = booked(app, datetime.datetime.now(), clips)
    if not fresh(app, ready["text"][app], clips):
        print(app, "has had this caption before, skipped")
        return
    if taken:
        print(app, "has a scheduled post at", taken["at"], "so this slot is taken, skipped")
        return
    if too_soon(app, clips):
        print(app, "posted less than 30 minutes ago, skipped; free again at", too_soon(app, clips).strftime("%H:%M"))
        return
    look(state["tabs"][app])
    wrong = [k for k, v in globals()[app + "_checks"](ready["text"]).items() if not v]
    if wrong:
        print(app, "changed since it was prepared, skipped:", wrong)
        return
    state["ready"].pop(app)  # never a second press for one preparation
    try:
        link = globals()[app + "_publish"](ready["text"])
    except Exception as error:
        print(app, "PRESSED, NOT CONFIRMED: look at the account before trying again:", error)
        link = "not confirmed"
    record(app, name, link, ready["text"][app], clips=clips)
    print(app, link)
    if app in ("instagram", "tiktok") and link != "not confirmed":
        try:
            wrong = live_caption(app, link)
            print(app, "CAPTION, tell the user:" if wrong else "caption and hashtags are live", *wrong)
        except Exception as error:
            print(app, "CAPTION NOT CHECKED, look at it:", error)


def live_caption(app, link):
    """Opens the post and says what is wrong with the caption people see; an empty list means nothing."""
    cdp("Page.navigate", url=link)
    if app == "instagram":
        until(lambda: has("[aria-label='Add a comment…'],textarea,form"), 30, "the reel")
        time.sleep(4)
        shown, address = js("(document.querySelector('meta[property=\"og:title\"]')||{}).content") or "", "/explore/"
    else:
        until(lambda: has("[data-e2e*=desc]"), 30, "the video")
        time.sleep(3)
        shown, address = js("[...document.querySelectorAll('[data-e2e*=desc]')].map(e=>e.innerText).join(' ')") or "", "/tag/"
    text = next(p["text"] for p in reversed(posted()) if p["app"] == app and p["link"] == link)
    links = json.loads(js(f"JSON.stringify([...document.querySelectorAll('a[href*=\"{address}\"]')].map(a=>a.innerText.trim().toLowerCase()))"))
    wrong = [f"{tag} is not a link" for tag in hashtags(text) if tag.lower() not in links]
    if " ".join(text.split())[:40] not in " ".join(shown.split()):
        wrong.insert(0, "the caption is missing")
    return wrong


def tiktok_publish(text):
    js("[...document.querySelectorAll('button')].filter(b=>b.innerText.trim()=='Post').pop().click()")
    try:
        until(lambda: "/tiktokstudio/content" in js("location.href"), 60, "TikTok to take the post")
    except RuntimeError:  # it can take the post and stay on the form, so ask the list of posts before giving up
        if wants_user():
            raise
        cdp("Page.navigate", url="https://www.tiktok.com/tiktokstudio/content")
    start = text["tiktok"][:40]
    return until(lambda: js(f"""(()=>{{const a=[...document.querySelectorAll('a[href*="/video/"]')].find(a=>a.innerText.includes({json.dumps(start)}));return a&&a.href}})()"""), 60, "the new post in the list")


def instagram_publish(text):
    press("Share", "[role=dialog]")
    until(lambda: "Your reel has been shared" in page_text(), 180, "Instagram to share the reel")
    old = [p["link"] for p in posted() if p["app"] == "instagram"]

    def newest():
        """The profile can show its old list for a while, so a link we already have is not the new one."""
        cdp("Page.navigate", url=f"https://www.instagram.com/{HANDLE}/")
        link = until(lambda: js(f"""(document.querySelector('a[href*="/{HANDLE}/reel/"]')||{{}}).href"""), 20)
        return link if link not in old else time.sleep(4)
    return until(newest, 90, "the new reel")


def youtube_visibility():
    for _ in range(3):
        js(f"document.querySelector('{BOX} #next-button').click()")
        time.sleep(1.5)
    until(lambda: has(f"{BOX} [name=PUBLIC]"), 20, "the visibility step")


def on_channel(link):
    """Asks the video's public page, as a stranger would: the form can close as if all went well with nothing posted."""
    page = "https://www.youtube.com/watch?v=" + re.split(r"[/=]", link.rstrip("/"))[-1]
    asked = urllib.request.Request(page, headers={"User-Agent": "Mozilla/5.0", "Accept-Language": "en"})
    with urllib.request.urlopen(asked, timeout=20) as answer:
        found = answer.read().decode("utf-8", "ignore")
    return '"playabilityStatus":{"status":"OK"' in found and CHANNEL in found


def in_studio(title):
    """The address of a public video with this title from the channel's own lists, Shorts first, or None."""
    for tab in ("short", "upload"):
        cdp("Page.navigate", url=f"https://studio.youtube.com/channel/{CHANNEL}/videos/{tab}")
        try:
            edit = until(lambda: js(f"""(()=>{{const r=[...document.querySelectorAll('ytcp-video-row')].find(r=>r.innerText.includes({json.dumps(title)})&&/\\bPublic\\b/.test(r.innerText));
                return r&&(r.querySelector('a[href*="/video/"]')||{{}}).href}})()"""), 20)
        except RuntimeError:
            continue
        return ("https://www.youtube.com/shorts/" if tab == "short" else "https://youtu.be/") + edit.split("/video/")[1].split("/")[0]


def youtube_publish(text):
    youtube_visibility()
    js(f"document.querySelector('{BOX} [name=PUBLIC]').click()")
    until(lambda: js(f"document.querySelector('{BOX} [name=PUBLIC]').getAttribute('aria-checked')") == "true", 10, "Public")
    js(f"document.querySelector('{BOX} #done-button').click()")
    try:
        until(lambda: "Video published" in page_text(), 120, "YouTube to publish")
        link = js("""(document.querySelector('a[href*="youtube.com/shorts/"],a[href*="youtu.be/"]')||{}).href""")
    except RuntimeError:  # it can publish without saying so
        link = None if wants_user() else in_studio(text["youtube"]["title"])
        if not link:
            raise
    until(lambda: on_channel(link), 90, "the video to be public")
    return link


def go(name, captions=None, apps=APPS, again=False):
    """The whole post without a person: about 100 seconds for all three."""
    try:
        for app in apps:
            prepare(name, [app], captions, again)
            publish(name, [app], again)
    finally:
        discard()


def enter():
    for kind in ("keyDown", "keyUp"):
        cdp("Input.dispatchKeyEvent", type=kind, key="Enter", code="Enter", windowsVirtualKeyCode=13, **({"text": "\r"} if kind == "keyDown" else {}))


def youtube_time(moment):
    """Sets the date and time under Schedule and says whether the page shows them. Presses nothing that saves."""
    day, clock = f"{moment:%b} {moment.day}, {moment.year}", f"{moment.hour % 12 or 12}:{moment:%M %p}"
    if not has(f"{BOX} #datepicker-trigger"):
        js(f"document.querySelector('{BOX} #second-container-expand-button').click()")
    until(lambda: has(f"{BOX} #datepicker-trigger"), 10, "the schedule box")
    js(f"document.querySelector('{BOX} #datepicker-trigger').click()")
    date_box = "[...document.querySelectorAll('ytcp-date-picker input')].filter(e=>e.getClientRects().length).pop()"
    until(lambda: js(f"!!({date_box})"), 10, "the date box")
    time_box = f"document.querySelector('{BOX} #time-of-day-container input')"
    for box, value in ((date_box, day), (time_box, clock)):
        js(f"(()=>{{const e={box};e.focus();e.select()}})()")
        cdp("Input.insertText", text=value)
        enter()
        time.sleep(1)
    return (same(js(f"document.querySelector('{BOX} #datepicker-trigger').innerText"), day) and same(js(f"{time_box}.value"), clock)
            and js(f"document.querySelector('{BOX} #done-button').innerText").strip() == "Schedule")


def youtube_schedule(moment, press_it):
    youtube_visibility()
    if not youtube_time(moment):
        raise RuntimeError("YouTube does not show the planned time")
    link = js(f"""(document.querySelector('{BOX} a[href*="youtube.com/shorts/"],{BOX} a[href*="youtu.be/"]')||{{}}).href""")
    if press_it:
        js(f"document.querySelector('{BOX} #done-button').click()")
        until(lambda: "Video scheduled" in page_text(), 120, "YouTube to confirm the schedule")
    return link


def tiktok_time(moment):
    """Sets TikTok's date and time and says whether the page shows them. Presses nothing that saves."""
    js("document.querySelector('input[type=radio][value=schedule]').click()")
    time.sleep(1)
    if "Allow your video to be saved for scheduled posting?" in page_text():
        raise RuntimeError("TikTok asks again whether it may save videos for scheduling: only the user answers that")
    js("[...document.querySelectorAll('button')].filter(b=>b.innerText.trim()=='Got it').forEach(b=>b.click())")  # news about the editor lies over the page

    def box(label):
        return f"""document.querySelector('.scheduled-picker [aria-label="{label}"]')"""

    def opened(label):
        until(lambda: js(f"!!{box(label)}"), 10, label)
        js(f"{box(label)}.scrollIntoView({{block:'center'}});{box(label)}.click()")
        until(lambda: js(f"{box(label)}.dataset.open") == "true", 5, label + " to open")

    opened("Select date")
    title = "document.querySelector('.DatePicker__title').innerText.replace(/\\s+/g,' ').trim()"
    for _ in range(3):
        if js(title) == f"{moment:%B %Y}":
            break
        js("""document.querySelector('[aria-label="Next month"]').click()""")
        time.sleep(0.6)
    day = f"[...document.querySelectorAll('.DatePicker__day:not([disabled])')].find(b=>/{moment:%B} {moment.day}(st|nd|rd|th), {moment.year}$/.test(b.getAttribute('aria-label')))"
    until(lambda: js(f"(()=>{{const e={day};if(!e)return false;e.click();return true}})()"), 5, "that day to be free to pick")
    time.sleep(0.6)
    opened("Select time")
    for part, value in (("Hours", f"{moment:%H}"), ("Minutes", f"{moment:%M}")):
        until(lambda: js(f"""(()=>{{const e=document.querySelector('[role=option][aria-label="{part} {value}"]');if(!e)return false;e.click();return true}})()"""), 5, f"{part} {value}")
        time.sleep(0.6)
    return (same(js(box("Select date") + ".innerText"), f"{moment:%b} {moment.day}, {moment.year}") and same(js(box("Select time") + ".innerText"), f"{moment:%H:%M}")
            and js("[...document.querySelectorAll('button')].some(b=>b.innerText.trim()=='Schedule')"))


def tiktok_schedule(moment, press_it):
    if not tiktok_time(moment):
        raise RuntimeError("TikTok does not show the planned time")
    if press_it:
        js("[...document.querySelectorAll('button')].filter(b=>b.innerText.trim()=='Schedule').pop().click()")
        until(lambda: "/tiktokstudio/content" in js("location.href"), 60, "TikTok to take the schedule")
    return "scheduled"


# How far ahead each app's own scheduler takes a post. An app that is missing has none in the browser we can use.
AHEAD = {"youtube": datetime.timedelta(days=365), "tiktok": datetime.timedelta(days=29)}
GAP = datetime.timedelta(minutes=45)
SOON = datetime.timedelta(minutes=30)


def check_plan(plan, approved, clips=CLIPS, now=None):
    """What is wrong with a plan, in words; an empty list means it can run.

    One entry per post: {"video", "app", "at": "2026-12-29T12:00" (this computer's time), "text", "repeat": true}.
    `text` is what that app's part of the captions looks like. `repeat` marks a video that goes up again on purpose."""
    now = now or datetime.datetime.now()
    wrong, before = [], posted(clips)
    for i, item in enumerate(plan):
        app, name, at = item["app"], item["video"], when(item)
        spot = f"{app} {item['at']} {name}:"
        earlier = [p for p in before if p["app"] == app] + [p for p in plan[:i] if p["app"] == app]
        if name not in approved:
            wrong.append(f"{spot} not approved")
        if not (Path(clips) / name / "video.mp4").exists():
            wrong.append(f"{spot} no finished video")
        if app not in APPS or at < now + SOON or at > now + AHEAD.get(app, datetime.timedelta(days=30)):
            wrong.append(f"{spot} too soon or too far ahead")
        if app == "tiktok" and at.minute % 5:
            wrong.append(f"{spot} TikTok only takes every fifth minute")
        if any(p["video"] == name for p in earlier) and not item.get("repeat"):
            wrong.append(f"{spot} already used on this app and not marked as a repeat")
        if any(p.get("text") == item["text"] for p in earlier):
            wrong.append(f"{spot} the same caption as another post")
        if any(abs(when(p) - at) < GAP for p in plan[:i] if p["app"] == app) or booked(app, at, clips):
            wrong.append(f"{spot} less than 45 minutes from another post")
    return wrong


def batch(plan, approved, press_it=False, clips=CLIPS):
    """Puts a plan into the apps' own schedulers, so the computer can be off when they go out. Without `press_it` it
    stops at the last button. Entries for an app without a scheduler stay in the plan for `planned_now`."""
    wrong = check_plan(plan, approved, clips)
    if wrong:
        print("NOTHING DONE:", *wrong, sep="\n  ")
        return
    for item in plan:
        app, name, at = item["app"], item["video"], when(item)
        if app not in AHEAD:
            print(app, item["at"], name, "has no scheduler here, stays for the live run")
            continue
        text = {app: item["text"]}
        pressed = False
        try:
            prepare(name, [app], text, again=True, clips=clips)
            if app not in state["ready"]:
                continue
            attached()
            look(state["tabs"][app])
            pressed = press_it
            link = globals()[app + "_schedule"](at, press_it)
            print(app, item["at"], name, link if press_it else "READY, not pressed")
        except Exception as error:
            link = "not confirmed"
            print(app, item["at"], name, "LOOK AT THE ACCOUNT BEFORE TRYING AGAIN:" if pressed else "FAILED:", error)
        finally:
            discard()
        if pressed:
            record(app, name, link, item["text"], at, clips)


def planned_now(plan, clips=CLIPS, now=None):
    """The entries of a plan that are due about now on an app without a scheduler. Post each with
    go(video, {app: text}, [app], again=True), which records it, so it is not due twice."""
    now, done = now or datetime.datetime.now(), posted(clips)
    return [item for item in plan if item["app"] not in AHEAD and abs(when(item) - now) < GAP
            and not any(p["app"] == item["app"] and p.get("text") == item["text"] for p in done)]


def discard():
    """After a dry run, and at the end of every post: closes what is still open. YouTube keeps a private draft, which only the user deletes."""
    attached()
    for app in list(state["tabs"]):
        close(app)
    state["ready"].clear()
    tidy()
