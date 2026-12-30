#!/usr/bin/env python3
"""Generate the silent 44.1 kHz mono WAV used by background keep-alive.

Run from the console/ directory:
    python3 tools/gen_silence.py [--output app/silence.wav]
"""
import argparse
import wave
from pathlib import Path


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", default=None,
                        help="output wav (default: app/silence.wav)")
    args = parser.parse_args()

    root = Path(__file__).resolve().parent.parent
    output = Path(args.output) if args.output else root / "app" / "silence.wav"
    output = output.expanduser().resolve()
    output.parent.mkdir(parents=True, exist_ok=True)

    with wave.open(str(output), "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(44100)
        handle.writeframes(b"\x00\x00" * 44100)
    print(f"wrote {output} ({output.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
