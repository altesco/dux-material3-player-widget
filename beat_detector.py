#!/usr/bin/env python3
"""Real-time tempo-locked beat detector using parec + libaubio (no pip deps)."""

import ctypes
import ctypes.util
import signal
import subprocess
import sys
import time

SAMPLE_RATE = 44100
BUF_SIZE = 1024
HOP_SIZE = 512
BYTES_PER_HOP = HOP_SIZE * 4  # float32le mono
MIN_BEAT_INTERVAL = 0.22  # seconds (caps ~272 BPM)


class FVec(ctypes.Structure):
    _fields_ = [
        ("length", ctypes.c_uint),
        ("data", ctypes.POINTER(ctypes.c_float)),
    ]


def load_aubio():
    lib_name = ctypes.util.find_library("aubio") or "libaubio.so.5"
    lib = ctypes.CDLL(lib_name)

    lib.new_fvec.argtypes = [ctypes.c_uint]
    lib.new_fvec.restype = ctypes.POINTER(FVec)
    lib.del_fvec.argtypes = [ctypes.POINTER(FVec)]
    lib.del_fvec.restype = None

    lib.new_aubio_tempo.argtypes = [ctypes.c_char_p, ctypes.c_uint, ctypes.c_uint, ctypes.c_uint]
    lib.new_aubio_tempo.restype = ctypes.c_void_p
    lib.aubio_tempo_do.argtypes = [ctypes.c_void_p, ctypes.POINTER(FVec), ctypes.POINTER(FVec)]
    lib.aubio_tempo_do.restype = None
    lib.aubio_tempo_set_silence.argtypes = [ctypes.c_void_p, ctypes.c_float]
    lib.aubio_tempo_set_silence.restype = ctypes.c_uint
    lib.aubio_tempo_get_bpm.argtypes = [ctypes.c_void_p]
    lib.aubio_tempo_get_bpm.restype = ctypes.c_float
    lib.aubio_tempo_get_confidence.argtypes = [ctypes.c_void_p]
    lib.aubio_tempo_get_confidence.restype = ctypes.c_float
    lib.del_aubio_tempo.argtypes = [ctypes.c_void_p]
    lib.del_aubio_tempo.restype = None

    return lib


def main():
    lib = load_aubio()
    in_vec = lib.new_fvec(HOP_SIZE)
    out_vec = lib.new_fvec(2)
    tempo = lib.new_aubio_tempo(b"default", BUF_SIZE, HOP_SIZE, SAMPLE_RATE)
    if not tempo:
        sys.stderr.write("Failed to initialize aubio_tempo\n")
        return 1

    # Ignore near-silence so background hiss never triggers phantom beats
    lib.aubio_tempo_set_silence(tempo, ctypes.c_float(-60.0))

    parec_proc = subprocess.Popen(
        [
            "parec",
            "--raw",
            "--format=float32le",
            f"--rate={SAMPLE_RATE}",
            "--channels=1",
            "-d",
            "@DEFAULT_MONITOR@",
            "--latency-msec=15",
            "--client-name=m3player-monitor",
            "--stream-name=system-monitor",
        ],
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
    )

    running = True

    def handle_stop(_signum, _frame):
        nonlocal running
        running = False
        if parec_proc.poll() is None:
            parec_proc.terminate()

    signal.signal(signal.SIGTERM, handle_stop)
    signal.signal(signal.SIGINT, handle_stop)

    # Zero-copy float32 view directly into aubio's input buffer
    in_buf = (ctypes.c_float * HOP_SIZE).from_address(
        ctypes.addressof(in_vec.contents.data.contents)
    )

    last_beat = 0.0
    stream = parec_proc.stdout
    chunk = bytearray()

    try:
        while running and stream is not None:
            need = BYTES_PER_HOP - len(chunk)
            data = stream.read(need)
            if not data:
                break
            chunk.extend(data)
            if len(chunk) < BYTES_PER_HOP:
                continue

            ctypes.memmove(in_buf, bytes(chunk), BYTES_PER_HOP)
            chunk.clear()

            lib.aubio_tempo_do(tempo, in_vec, out_vec)
            if out_vec.contents.data[0] != 0.0:
                now = time.monotonic()
                if now - last_beat >= MIN_BEAT_INTERVAL:
                    last_beat = now
                    bpm = lib.aubio_tempo_get_bpm(tempo)
                    conf = lib.aubio_tempo_get_confidence(tempo)
                    sys.stdout.write(f"BEAT {bpm:.1f} {conf:.2f}\n")
                    sys.stdout.flush()
    finally:
        if parec_proc.poll() is None:
            parec_proc.terminate()
            try:
                parec_proc.wait(timeout=1.0)
            except subprocess.TimeoutExpired:
                parec_proc.kill()
        lib.del_aubio_tempo(tempo)
        lib.del_fvec(in_vec)
        lib.del_fvec(out_vec)

    return 0


if __name__ == "__main__":
    sys.exit(main())
