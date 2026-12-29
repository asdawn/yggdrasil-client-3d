"""Mux the rendered frames and 48 kHz master. Paths are relative to this file."""
from pathlib import Path
import subprocess
import imageio_ffmpeg
import soundfile

ROOT = Path(__file__).resolve().parents[2]
CACHE = ROOT.parent / ".cache" / "teaser"
OUT = ROOT / "doc" / "teaser"
OUT.mkdir(exist_ok=True, parents=True)
FILM = OUT / "Reliquia.mp4"
FF = imageio_ffmpeg.get_ffmpeg_exe()
FRAMES = 1260


def run(*args):
    subprocess.run([FF,"-hide_banner","-nostdin","-loglevel","error","-xerror","-y",*args],check=True)


def encode():
    for f in range(FRAMES):
        jpg = CACHE / f"f{f:04d}.jpg"
        if not jpg.exists() or jpg.stat().st_size < 1000:
            raise ValueError(f"Bad frame {f}")
    wav = CACHE / "score.wav"
    sound = soundfile.info(wav)
    if (sound.channels,sound.samplerate,sound.frames) != (2,48000,42*48000):
        raise ValueError("Expected 42 seconds of stereo at 48 kHz")
    run("-framerate","30","-start_number","0","-i",CACHE / "f%04d.jpg","-i",wav,
        "-vf","scale=in_range=full:out_range=tv:in_color_matrix=bt601:out_color_matrix=bt709:flags=lanczos,pad=1920:1080:0:60:black,format=yuv420p,setsar=1",
        "-t","42","-c:v","libx264","-preset","fast","-crf","16","-profile:v","high","-level","4.1",
        "-maxrate","35M","-bufsize","45M","-threads","6","-g","60","-color_range","tv","-colorspace","bt709",
        "-color_primaries","bt709","-color_trc","bt709","-c:a","aac","-b:a","256k","-ar","48000","-movflags","+faststart",
        "-metadata","title=遗迹传说 · 失声的铜铃","-metadata","comment=RELIQUIA | 3D cinematic",FILM)
    print("Encoded", FILM, FILM.stat().st_size,flush=True)
    run("-i",FILM,"-map","0:v:0","-map","0:a:0","-f","null","-")
    run("-i",FILM,"-vf","fps=1/2:start_time=0,scale=384:216,tile=3x7","-frames:v","1","-q:v","2",CACHE / "proof.jpg")
    print("Full decode OK")


if __name__ == "__main__":
    encode()
