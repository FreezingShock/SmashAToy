"""The few Windows calls the recorder needs: finding and moving the Studio window, and turning a screen's
picture to portrait and back."""
import ctypes, subprocess, time
from ctypes import wintypes as w

user = ctypes.WinDLL("user32", use_last_error=True)
user.SetProcessDpiAwarenessContext.argtypes = [ctypes.c_void_p]
user.SetProcessDpiAwarenessContext(ctypes.c_void_p(-4))  # real pixels, whatever the screen's scaling
EACH = ctypes.WINFUNCTYPE(w.BOOL, w.HWND, w.LPARAM)
user.SetWindowPos.argtypes = [w.HWND, w.HWND, ctypes.c_int, ctypes.c_int, ctypes.c_int, ctypes.c_int, w.UINT]
QUIET = 0x0004 | 0x0010 | 0x0400  # keep the order, don't take focus, don't ask the window about the size


class Placement(ctypes.Structure):
    _fields_ = [("length", w.UINT), ("flags", w.UINT), ("showCmd", w.UINT), ("min", w.POINT), ("max", w.POINT), ("normal", w.RECT)]


class Mode(ctypes.Structure):
    """DEVMODEW, with the fields a screen uses."""
    _fields_ = [("name", w.WCHAR * 32), ("spec", w.WORD), ("driver", w.WORD), ("size", w.WORD), ("extra", w.WORD), ("fields", w.DWORD),
                ("x", w.LONG), ("y", w.LONG), ("turn", w.DWORD), ("fixed", w.DWORD), ("color", w.SHORT), ("duplex", w.SHORT),
                ("yres", w.SHORT), ("tt", w.SHORT), ("collate", w.SHORT), ("form", w.WCHAR * 32), ("log", w.WORD), ("bits", w.DWORD),
                ("width", w.DWORD), ("height", w.DWORD), ("flags", w.DWORD), ("hertz", w.DWORD), ("rest", w.DWORD * 8)]


class Device(ctypes.Structure):
    _fields_ = [("cb", w.DWORD), ("name", w.WCHAR * 32), ("text", w.WCHAR * 128), ("state", w.DWORD), ("id", w.WCHAR * 128), ("key", w.WCHAR * 128)]


def windows():
    """[(handle, title, class, process id)] of everything visible."""
    out = []

    def one(handle, _):
        if user.IsWindowVisible(handle):
            title, kind = ctypes.create_unicode_buffer(512), ctypes.create_unicode_buffer(256)
            user.GetWindowTextW(handle, title, 512)
            user.GetClassNameW(handle, kind, 256)
            process = w.DWORD()
            user.GetWindowThreadProcessId(handle, ctypes.byref(process))
            if title.value:
                out.append((handle, title.value, kind.value, process.value))
        return True
    user.EnumWindows(EACH(one), 0)
    return out


def studio():
    found = [x for x in windows() if x[1].endswith("Roblox Studio") and "QWindowIcon" in x[2]]
    if len(found) != 1:
        raise SystemExit(f"{len(found)} Studio windows with a place open; the recorder needs exactly one")
    return found[0]


def rect(handle):
    r = w.RECT()
    user.GetWindowRect(handle, ctypes.byref(r))
    return r.left, r.top, r.right - r.left, r.bottom - r.top


def place(handle, x, y, width, height):
    user.SetWindowPos(handle, None, x, y, width, height, QUIET)
    time.sleep(0.8)


def remember(handle):
    p = Placement(length=ctypes.sizeof(Placement))
    user.GetWindowPlacement(handle, ctypes.byref(p))
    return p


def put_back(handle, p):
    user.SetWindowPlacement(handle, ctypes.byref(p))


def restore(handle):
    user.ShowWindow(handle, 9)  # a maximized window can't be moved
    time.sleep(0.5)


def close(process):
    """Asks one program to close, its window in the tray included. Never forces it."""
    subprocess.run(["taskkill", "/PID", str(process)], capture_output=True)


def on_top(handle, on):
    """Above the other windows of its screen without taking the keyboard, so nothing covers the game."""
    user.SetWindowPos(handle, -1 if on else -2, 0, 0, 0, 0, 0x0001 | 0x0002 | 0x0010)


def screens():
    """[(device, mode, is the main one)]"""
    out = []
    for i in range(16):
        d = Device(cb=ctypes.sizeof(Device))
        if user.EnumDisplayDevicesW(None, i, ctypes.byref(d), 0) and d.state & 1:
            out.append((d.name, now(d.name), bool(d.state & 4)))
    return out


def now(device):
    m = Mode(size=ctypes.sizeof(Mode))
    if not user.EnumDisplaySettingsW(device, -1, ctypes.byref(m)):
        raise RuntimeError(f"no settings for {device}")
    return m


def show(device, mode):
    """Until the next restart at most: nothing is written to the registry."""
    mode.fields = 0x80 | 0x20 | 0x80000 | 0x100000 | 0x400000  # turn, place, width, height, hertz
    code = user.ChangeDisplaySettingsExW(device, ctypes.byref(mode), None, 0, None)
    if code:
        raise RuntimeError(f"Windows refused the screen change ({code})")
    time.sleep(3)


def portrait(device):
    """Turns the picture and returns (the mode to go back to, the new one)."""
    before, after = now(device), now(device)
    if before.height < before.width:
        after.width, after.height, after.turn = before.height, before.width, 1
        show(device, after)
    return before, now(device)
