"""Render the .blend files that `stage.py --pack` wrote, on any computer with Blender 5.1 or newer.

    blender --background --factory-startup --python render_pack.py -- <folder with the files> <folder for the pictures>

Uses the graphics card when there is one. Skips pictures that exist, so a stopped run can be started again.
Writes log.txt beside the pictures; its last line is DONE or FAILED with the names.
"""
import glob, os, sys, time, traceback

import bpy

source, out = (os.path.abspath(x) for x in sys.argv[sys.argv.index("--") + 1:][:2])
os.makedirs(out, exist_ok=True)


def say(text):
    print("PACK", text, flush=True)
    with open(os.path.join(out, "log.txt"), "a", encoding="utf-8") as f:
        f.write(text + "\n")


def card():
    """Turns the graphics card on and gives its name, or None."""
    prefs = bpy.context.preferences.addons["cycles"].preferences
    for kind in ("OPTIX", "CUDA", "HIP", "ONEAPI", "METAL"):
        try:
            prefs.compute_device_type = kind
            prefs.refresh_devices()
        except Exception:  # not in this build of Blender
            continue
        found = [d for d in prefs.devices if d.type == kind]
        if found:
            for d in prefs.devices:
                d.use = d.type == kind
            return f"{kind} {found[0].name}"
    return None


def render(path, picture):
    bpy.ops.wm.open_mainfile(filepath=path, load_ui=False)
    s = bpy.context.scene
    s.cycles.device = "GPU" if gpu else "CPU"
    s.render.threads_mode = "AUTO"
    part = os.path.join(out, "part.png")  # named only once whole
    s.render.filepath = part
    bpy.ops.render.render(write_still=True)
    os.replace(part, picture)


gpu = card()
say(f"Blender {bpy.app.version_string}, {gpu or 'no graphics card found, using the processor'}")
failed = []
for path in sorted(glob.glob(os.path.join(source, "*.blend"))):
    name = os.path.basename(path)[:-6]
    picture = os.path.join(out, name + ".png")
    if os.path.exists(picture):
        continue
    for attempt in ("first", "second"):
        start = time.time()
        try:
            render(path, picture)
            say(f"{name} {time.time() - start:.0f}s")
            break
        except Exception:
            say(f"{name} failed, {attempt} try\n{traceback.format_exc()}")
            gpu = gpu if attempt == "first" else None  # a full card: the rest go on the processor
    else:
        failed.append(name)
say("FAILED " + ", ".join(failed) if failed else "DONE")
