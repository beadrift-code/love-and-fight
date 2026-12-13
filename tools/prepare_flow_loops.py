"""Build the three Crows Nest loops from the original Flow Music M4A downloads.

Run with the directory containing all three originals. FFMPEG may point to
an ffmpeg build with the native Vorbis encoder. No network access needed.
"""
from array import array
from math import cos, pi
import os
from pathlib import Path
import subprocess
import sys


RATE = 44100
AUDIO = Path(__file__).resolve().parents[1] / "assets/audio"
FFMPEG = os.environ.get("FFMPEG", "ffmpeg")
# Paired locations in decoded stereo frames (first statement, later reprise).
# The full opening plays once. The end morphs into the lead-in to the repeat.
TRACKS = {
    "title": ("When the Rooks Return", 141252, 7196985, .65),
    "manor": ("A Light Left On", 302306, 6769931, .72),
    "escape": ("The Last Cage", 886586, 6274786, .50),
}


def prepare(directory, name, title, start, end, overlap):
    samples = array("h", subprocess.check_output([
        FFMPEG, "-v", "error", "-i", str(directory / (title + ".m4a")),
        "-ar", str(RATE), "-ac", "2", "-f", "s16le", "-",
    ]))
    if sys.byteorder != "little":
        samples.byteswap()
    if len(samples) < 2 * end:
        raise ValueError(f"Source too short for the selected passage in {title}")
    # Match the native Vorbis block boundary, preserving the phrase length.
    start -= end % 1024
    end -= end % 1024
    duration = round(overlap * RATE)
    for i in range(duration):
        mix = .5 - .5 * cos(pi * i / (duration - 1))
        for ch in range(2):
            a = (start - duration + i) * 2 + ch
            b = (end - duration + i) * 2 + ch
            samples[b] = round(samples[b] * (1 - mix) + samples[a] * mix)
    if sys.byteorder != "little":
        samples.byteswap()
    dest = AUDIO / f"bgm_{name}.ogg"
    subprocess.run([
        FFMPEG, "-v", "error", "-y", "-ar", str(RATE), "-ac", "2",
        "-f", "s16le", "-i", "-", "-map_metadata", "-1",
        "-c:a", "vorbis", "-strict", "experimental", "-q:a", "10", str(dest),
    ], input=samples[:end * 2].tobytes(), check=True)
    print(f"{dest.name}: loop=true, loop_offset={start / RATE:.8f}, length={end / RATE:.7f}")


if __name__ == "__main__":
    for key, spec in TRACKS.items():
        prepare(Path(sys.argv[1]), key, *spec)
