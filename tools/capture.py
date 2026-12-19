"""Render Night Owl on an isolated, non-interactive Windows desktop (no focus stealing).

Usage: python tools/capture.py PATH_TO_GODOT_OR_NIGHTOWL.exe [godot args...] [-- user args...]
"""
import ctypes as c
from ctypes import wintypes as w
from pathlib import Path
import os
import subprocess
import sys
import uuid


class Startup(c.Structure):
    _fields_ = [
        ("cb", w.DWORD), ("reserved", w.LPWSTR), ("desktop", w.LPWSTR),
        ("title", w.LPWSTR), ("dimensions", w.DWORD * 7),
        ("show", w.WORD), ("reserved2", w.WORD), ("data", c.c_void_p),
        ("handles", w.HANDLE * 3),
    ]


class Process(c.Structure):
    _fields_ = [("process", w.HANDLE), ("thread", w.HANDLE),
                ("pid", w.DWORD), ("tid", w.DWORD)]


def run(executable, args, timeout_s=600):
    exe = Path(executable).resolve(strict=True)
    if "console" in exe.name.lower():
        raise ValueError("Use the GUI binary directly")
    root = Path(__file__).resolve().parents[1]
    user = c.WinDLL("user32", use_last_error=True)
    kernel = c.WinDLL("kernel32", use_last_error=True)
    user.CreateDesktopW.restype = w.HANDLE
    user.CreateDesktopW.argtypes = [w.LPCWSTR, w.LPCWSTR, c.c_void_p, w.DWORD, w.DWORD, c.c_void_p]
    user.CloseDesktop.argtypes = [w.HANDLE]
    kernel.CreateProcessW.argtypes = [w.LPCWSTR, w.LPWSTR, c.c_void_p, c.c_void_p,
                                     w.BOOL, w.DWORD, c.c_void_p, w.LPCWSTR,
                                     c.POINTER(Startup), c.POINTER(Process)]
    kernel.CloseHandle.argtypes = [w.HANDLE]
    kernel.WaitForSingleObject.argtypes = [w.HANDLE, w.DWORD]
    kernel.TerminateProcess.argtypes = [w.HANDLE, w.UINT]
    kernel.GetExitCodeProcess.argtypes = [w.HANDLE, c.POINTER(w.DWORD)]
    start = Startup()
    start.cb = c.sizeof(start)
    start.desktop = "NightOwl_" + uuid.uuid4().hex
    desktop = user.CreateDesktopW(start.desktop, None, None, 0, 0x87, None)
    if not desktop:
        raise c.WinError(c.get_last_error())
    info = Process()
    log = root / os.environ.get("CAPTURE_LOG", "run.log")
    is_exported = exe.name.lower().startswith("nightowl")
    work_dir = exe.parent if is_exported else root
    try:
        cmd = [str(exe)]
        if not is_exported:
            cmd += ["--path", str(root)]
        cmd += ["--audio-driver", "Dummy", "--log-file", str(log), *args]
        buf = c.create_unicode_buffer(subprocess.list2cmdline(cmd))
        if not kernel.CreateProcessW(str(exe), buf, None, None, False, 0, None,
                                     str(work_dir), c.byref(start), c.byref(info)):
            raise c.WinError(c.get_last_error())
        try:
            for tick in range(timeout_s):
                if kernel.WaitForSingleObject(info.process, 1000) == 0:
                    break
                if tick >= 3 and log.exists():
                    head = log.read_bytes()[:16384]
                    if b"SCRIPT ERROR:" in head or b"SHADER ERROR:" in head:
                        kernel.TerminateProcess(info.process, 2)
                        raise RuntimeError(f"Godot reported an error in {log}")
            else:
                kernel.TerminateProcess(info.process, 2)
                raise TimeoutError("Godot run timed out")
            code = w.DWORD()
            kernel.GetExitCodeProcess(info.process, c.byref(code))
            return code.value
        finally:
            kernel.CloseHandle(info.thread)
            kernel.CloseHandle(info.process)
    finally:
        user.CloseDesktop(desktop)


if __name__ == "__main__":
    sys.exit(run(sys.argv[1], sys.argv[2:]))
