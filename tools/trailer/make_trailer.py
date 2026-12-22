#!/usr/bin/env python3
"""소개영상 합치기: 장면 avi + 글자 그림(png) + 배경음악 → mp4 (핸드폰에서 보기 좋은 1080p H.264).

쓰는 법: python3 tools/trailer/make_trailer.py <장면 avi 폴더> <글자 png 폴더> <결과.mp4>
       python3 tools/trailer/make_trailer.py play <장면 avi 폴더> <결과.mp4>   (자막 없는 플레이 영상)
 - 장면 avi: tests/trailer_video.gd 로 찍는다 (파일 이름 = 장면 이름)
 - 글자 png: tools/trailer/captions.py 로 만든다 (title_bg, title_logo, end_logo, c_*)
"""
import os
import subprocess
import sys

FPS = 30
# (장면, 시작 프레임, 길이 프레임, 글자 그림 또는 None)
CUTS = [
    ("fp_sword", 22, 96, "c_duel"),
    ("fp_daggers", 60, 60, "c_weapons"),
    ("fp_hammer", 62, 48, None),
    ("fp_magic", 150, 50, None),
    ("fp_bow", 150, 50, None),
    ("fp_pistol", 60, 45, None),
    ("fp_kusa", 90, 60, None),
    ("fly_a", 10, 52, "c_a"),
    ("fly_b", 10, 52, "c_b"),
    ("fly_c", 10, 52, "c_c"),
    ("fly_d", 10, 52, "c_d"),
    ("lineup", 20, 130, "c_look"),
    ("squad", 90, 110, "c_squad"),
    ("fly_p", 20, 60, "c_practice"),
    ("finish", 128, 112, None),
]
# 보여주기용 플레이 영상: 자막·로고 없이 게임 화면만 길게 (-- play)
PLAY_CUTS = [
    ("duel_long", 12, 348), ("fp_sword", 15, 175), ("sk_blink", 12, 218), ("fp_daggers", 15, 165),
    ("sk_grapple", 12, 208), ("fp_hammer", 15, 155), ("sk_reflect", 12, 208), ("fp_magic", 15, 225),
    ("sk_decoy", 12, 208), ("fp_kusa", 15, 155), ("fp_bow", 100, 140), ("fp_pistol", 15, 170), ("fp_shuriken", 15, 225),
    ("duo", 12, 228), ("squad", 12, 198), ("train", 100, 160), ("finish", 12, 228),
]
# 새 필살기 영상 (-- ults): 캐릭터 만들기 → 무기 12종이 필살기를 쓰며 싸움 → 1대3 → 마지막 한 방
ULT_CUTS = [("editor2", 10, 290)] + [(f"u_{w}", 60, 190) for w in [
    "sword", "greatsword", "daggers", "spear", "staff", "shuriken", "fists", "kusarigama",
    "hammer", "bow", "pistol", "magic", "squad"]] + [("finish", 12, 228)]
# 2026-12-22 새 소개영상 (-- v2): 캐릭터 만들기 → 막고·피하고·스킬 섞는 결투 → 무기별 필살기 → (2대2·협공) → 마지막 한 방
# 장면은 tests/trailer_video.gd 의 d_* (어려움 AI, dyn), 필살기는 대개 70·165 프레임 즈음
CUTS_V2 = [
    ("editor2", 20, 110, "c_make"),
    ("d_sword", 42, 100, "c_parry"),
    ("d_daggers", 42, 62, "c_skill"),
    ("d_spear", 112, 58, None),
    ("d_staff", 56, 56, None),
    ("d_greatsword", 62, 62, "c_ult"),
    ("d_fists", 156, 62, None),
    ("d_kusa", 62, 58, None),
    ("d_bow", 62, 72, None),
    ("d_hammer", 58, 58, None),
    ("d_pistol", 62, 60, None),
    ("d_magic", 62, 62, None),
    ("d_shuriken", 158, 64, None),
    ("team2", 25, 60, "c_2v2"),     # 2대2 대기방 (tests/team_video.gd, PR #121 브랜치에서 찍음)
    ("team2", 240, 90, None),       # 2대2 경기
    ("co_3", 45, 90, "c_coop"),
    ("co_2", 45, 60, None),
    ("d_finish", 140, 118, None),
]
# 같은 장면, 자막만 담백한 설명으로 (-- v2plain). 사용자: 말 거는 말투 없이 설명만
PLAIN_CAPS = {"c_make": "p_make", "c_parry": "p_duel", "c_skill": "p_skill", "c_ult": "p_ult", "c_2v2": "p_2v2", "c_coop": "p_coop"}
CUTS_V2_PLAIN = [(n, a, b, PLAIN_CAPS.get(c, c) if c else None) for (n, a, b, c) in CUTS_V2]
# 자막·인트로 없는 판 (-- clean): 캐릭터 만들기 + 싸움 위주. 무기마다 5초 (필살기 두 번이 들어가게)
CLEAN_CUTS = [("editor2", 10, 290)] + [(f"d_{w}", 45, 150) for w in [
    "sword", "greatsword", "daggers", "spear", "staff", "fists", "kusa", "bow", "hammer", "pistol", "magic", "shuriken"]] + [
    ("team2", 240, 150), ("co_3", 45, 150), ("co_2", 45, 150), ("d_finish", 140, 118)]
TITLE = 75     # 처음 로고 (프레임)
ENDING = 120   # 끝 로고


def run(cmd):
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)


ENC = ["-c:v", "libx264", "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p", "-r", str(FPS),
       "-c:a", "aac", "-b:a", "192k", "-ar", "48000", "-ac", "2"]


def title(png_dir, out, logo, frames, sub_fade=False):
    d = frames / FPS
    # 로고가 살짝 커졌다가 자리를 잡고, 처음엔 하얗게 번쩍인다
    fc = (f"[1:v]format=rgba,scale=w='1920*(1.0+0.08*max(0\\,1-t/0.6))':h=-1:eval=frame,"
          f"fade=t=in:st=0:d=0.35:alpha=1[l];"
          f"[0:v][l]overlay=x='(W-w)/2':y='(H-h)/2':eval=frame:shortest=1,"
          f"fade=t=in:st=0:d=0.25:color=white,fade=t=out:st={d - 0.3}:d=0.3[v]")
    run(["ffmpeg", "-y", "-loop", "1", "-t", str(d), "-i", f"{png_dir}/title_bg.png", "-loop", "1", "-t", str(d),
         "-i", f"{png_dir}/{logo}.png", "-f", "lavfi", "-t", str(d), "-i", "anullsrc=r=48000:cl=stereo",
         "-filter_complex", fc, "-map", "[v]", "-map", "2:a", *ENC, out])


def cut(avi_dir, png_dir, out, name, start, length, cap):
    d = length / FPS
    ins = ["-ss", str(start / FPS), "-t", str(d), "-i", f"{avi_dir}/{name}.avi"]
    fc = "[0:v]scale=1920:1080:flags=lanczos,setsar=1,fps=30"
    if cap:
        ins += ["-loop", "1", "-t", str(d), "-i", f"{png_dir}/{cap}.png"]
        fc += (f"[b];[1:v]format=rgba,fade=t=in:st=0.12:d=0.25:alpha=1,"
               f"fade=t=out:st={max(0.5, d - 0.35)}:d=0.25:alpha=1[c];[b][c]overlay=0:0:shortest=1")
    fc += "[v];[0:a]aresample=48000,afade=t=in:d=0.04,afade=t=out:st=%f:d=0.08[a]" % (d - 0.08)
    run(["ffmpeg", "-y", *ins, "-filter_complex", fc, "-map", "[v]", "-map", "[a]", *ENC, out])


def play(avi_dir, out, cuts=None):
    cuts = cuts or PLAY_CUTS
    work = out + ".parts"
    os.makedirs(work, exist_ok=True)
    parts = []
    for i, (name, start, length) in enumerate(cuts):
        p = f"{work}/{i:02d}_{name}.mp4"
        cut(avi_dir, None, p, name, start, length, None)
        parts.append(p)
    with open(f"{work}/list.txt", "w") as f:
        for p in parts:
            f.write(f"file '{os.path.abspath(p)}'\n")
    total = sum(c[2] for c in cuts) / FPS
    run(["ffmpeg", "-y", "-f", "concat", "-safe", "0", "-i", f"{work}/list.txt", "-c:v", "copy",
         "-af", f"afade=t=out:st={total - 1.5}:d=1.5,alimiter=limit=0.95", "-c:a", "aac", "-b:a", "192k",
         "-movflags", "+faststart", out])
    print(f"=> {out} ({total:.1f}s)")


def main():
    if sys.argv[1] == "play":
        play(sys.argv[2], sys.argv[3])
        return
    if sys.argv[1] == "clean":
        play(sys.argv[2], sys.argv[3], CLEAN_CUTS)
        return
    if sys.argv[1] == "ults":
        play(sys.argv[2], sys.argv[3], ULT_CUTS)
        return
    cuts = CUTS
    if sys.argv[1] in ["v2", "v2plain"]:
        cuts = CUTS_V2 if sys.argv[1] == "v2" else CUTS_V2_PLAIN
        sys.argv.pop(1)
    avi_dir, png_dir, out = sys.argv[1], sys.argv[2], sys.argv[3]
    root = os.path.dirname(os.path.abspath(__file__))
    music = os.path.join(root, "..", "..", "audio", "music", "arena.ogg")
    work = out + ".parts"
    os.makedirs(work, exist_ok=True)
    parts = [f"{work}/00_title.mp4"]
    title(png_dir, parts[0], "title_logo", TITLE)
    for i, (name, start, length, cap) in enumerate(cuts):
        p = f"{work}/{i + 1:02d}_{name}.mp4"
        cut(avi_dir, png_dir, p, name, start, length, cap)
        parts.append(p)
    parts.append(f"{work}/99_end.mp4")
    title(png_dir, parts[-1], "end_logo", ENDING)
    with open(f"{work}/list.txt", "w") as f:
        for p in parts:
            f.write(f"file '{os.path.abspath(p)}'\n")
    body = f"{work}/body.mp4"
    run(["ffmpeg", "-y", "-f", "concat", "-safe", "0", "-i", f"{work}/list.txt", "-c", "copy", body])
    total = (TITLE + ENDING + sum(c[2] for c in cuts)) / FPS
    # 배경음악은 계속 깔고, 끝에서 줄인다. 게임 소리(칼·발소리)는 그 위에
    # 경기 음악의 '긴박한 층'(arena_epic)을 함께 깔아 더 박진감 있게 (게임 속 긴박한 순간과 같은 소리)
    epic = music.replace("arena.ogg", "arena_epic.ogg")
    fc = (f"[1:a][2:a]amix=inputs=2:normalize=0,volume=0.5,afade=t=in:d=0.6,afade=t=out:st={total - 2.0}:d=2.0[m];"
          f"[0:a]volume=1.1[g];[g][m]amix=inputs=2:duration=first:normalize=0,alimiter=limit=0.95[a]")
    run(["ffmpeg", "-y", "-i", body, "-stream_loop", "-1", "-i", music, "-stream_loop", "-1", "-i", epic, "-filter_complex", fc,
         "-map", "0:v", "-map", "[a]", "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-t", str(total),
         "-movflags", "+faststart", out])
    print(f"=> {out} ({total:.1f}s)")


if __name__ == "__main__":
    main()
