import argparse
import os

from casc import Casc

ADDON = "MesaDeSom_Sounds"


def lua_string(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def main():
    parser = argparse.ArgumentParser(description="Gera o índice de sons do addon a partir da instalação do WoW.")
    parser.add_argument("wow_dir", help='pasta do produto, ex.: "E:\\World of Warcraft"')
    parser.add_argument("listfile", help="community-listfile.csv do wowdev/wow-listfile")
    parser.add_argument("--interface", default="16001")
    parser.add_argument("--per-file", type=int, default=20000)
    args = parser.parse_args()

    casc = Casc(args.wow_dir)
    dirs = {}
    for line in open(args.listfile, encoding="utf8"):
        fid, path = line.rstrip("\n").split(";", 1)
        if path.endswith((".ogg", ".mp3")) and casc.exists(int(fid)):
            folder, name = path.rsplit("/", 1)
            dirs.setdefault(folder + "/", []).append((name, int(fid)))

    out_dir = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ADDON)
    for old in os.listdir(out_dir):
        if old.startswith("Data") and old.endswith(".lua"):
            os.remove(os.path.join(out_dir, old))

    files, lines, count, total = [], [], 0, 0

    def flush():
        name = "Data%02d.lua" % (len(files) + 1)
        with open(os.path.join(out_dir, name), "w", encoding="utf8", newline="\n") as f:
            f.write("local d = MesaDeSomSoundData or {}\nMesaDeSomSoundData = d\n")
            f.write("\n".join(lines) + "\n")
        files.append(name)

    for folder in sorted(dirs):
        entries = sorted(dirs[folder])
        items = [lua_string(folder)] + ["%s,%d" % (lua_string(n), fid) for n, fid in entries]
        lines.append("d[#d+1]={" + ",".join(items) + "}")
        count += len(entries)
        total += len(entries)
        if count >= args.per_file:
            flush()
            lines, count = [], 0
    if lines:
        flush()

    with open(os.path.join(out_dir, ADDON + ".toc"), "w", encoding="utf8", newline="\n") as f:
        f.write("## Interface: %s\n" % args.interface)
        f.write("## Title: Mesa de Som - Sons\n")
        f.write("## Notes: Índice de sons do jogo para a Mesa de Som.\n")
        f.write("## Author: Vinicius\n")
        f.write("## Version: @project-version@\n")
        f.write("## X-Curse-Project-ID: 1889685\n")
        f.write("## Dependencies: MesaDeSom\n")
        f.write("## LoadOnDemand: 1\n\n")
        f.write("\n".join(files) + "\n")

    print("%d sons em %d pastas, %d arquivos" % (total, len(dirs), len(files)))


if __name__ == "__main__":
    main()
