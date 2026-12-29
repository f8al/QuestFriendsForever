"""Validate the QFF release changelog and the distribution ZIP."""

import argparse
import re
import stat
from pathlib import Path
from zipfile import ZipFile

ADDON = "QuestFriendsForever"
TOC = f"{ADDON}.toc"
LUA_FILES = {"Providers.lua", "Planner.lua", "Gear.lua", "Sync.lua", "Panel.lua"}
PACKAGE_FILES = LUA_FILES | {
    TOC, "LICENSE", "README.md", "CHANGELOG.md", "CONTRIBUTING.md",
    "SECURITY.md", "TRADEMARKS.md", "QuestFriendsForever.mp3",
}
NUMBER = r"(?:0|[1-9][0-9]*)"
VERSION = re.compile(rf"(?:{NUMBER}\.{NUMBER}\.{NUMBER}(?:-(alpha|beta)[1-9][0-9]*)?|0\.3\.3a)")


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def validate_changelog(tag):
    lines = Path("CHANGELOG.md").read_text(encoding="utf-8").strip().splitlines()
    heading = re.fullmatch(r"#{1,6} Version (\S+)", lines[0] if lines else "")
    require(heading and VERSION.fullmatch(heading[1]),
            "CHANGELOG.md must start with a valid Version heading.")
    if tag:
        require(heading[1] == tag, f"CHANGELOG.md must start with Version {tag}.")
    notes = []
    for line in lines[1:]:
        if re.match(r"#{1,6} Version ", line):
            break
        notes.append(line)
    require(any(line.strip() for line in notes), "The current version needs release notes.")


def validate_archive(path, version):
    folder = f"{ADDON}/"
    expected = {folder + name for name in PACKAGE_FILES}
    with ZipFile(path) as archive:
        entries = archive.infolist()
        names = {entry.filename for entry in entries}
        require(len(names) == len(entries) and names == expected | {folder},
                f"Unexpected ZIP entries: {sorted(names - expected - {folder})}. "
                f"Missing: {sorted((expected | {folder}) - names)}. Entries must be unique.")
        for entry in entries:
            mode = entry.external_attr >> 16
            if entry.is_dir():
                require(stat.S_ISDIR(mode), f"Invalid directory entry: {entry.filename}")
            else:
                require(stat.S_ISREG(mode) and not mode & 0o111,
                        f"ZIP contains a non-regular or executable file: {entry.filename}")
        require(archive.testzip() is None, "ZIP integrity check failed.")
        sound = "QuestFriendsForever.mp3"
        require(archive.read(folder + sound) == Path(sound).read_bytes(),
                "Packaged ring audio differs from the source asset.")

        toc = archive.read(folder + TOC).decode("utf-8")
        for key, value in (
            ("Interface", "16001"), ("Version", version), ("X-Curse-Project-ID", "1912633"),
        ):
            values = re.findall(rf"^## {key}:[ \t]*([^\r\n]*)", toc, re.MULTILINE)
            require(values == [value], f"Expected exactly one TOC {key} value of {value}.")
        require("@project-version@" not in toc, "Unsubstituted TOC version.")
        lua_refs = [line.strip() for line in toc.splitlines()
                    if not line.lstrip().startswith("#") and line.strip().endswith(".lua")]
        require(len(lua_refs) == len(LUA_FILES) and set(lua_refs) == LUA_FILES,
                "TOC Lua entries must match the packaged Lua files.")

        for name in ("LICENSE", "CHANGELOG.md"):
            packaged = archive.read(folder + name).decode("utf-8").replace("\r\n", "\n")
            require(packaged == Path(name).read_text(encoding="utf-8"),
                    f"Packaged {name} differs from the source file.")
            if name == "LICENSE":
                require("GNU GENERAL PUBLIC LICENSE\n" in packaged
                        and "Version 3, 29 June 2007" in packaged, "GPLv3 license missing.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--tag")
    parser.add_argument("--archive", type=Path)
    parser.add_argument("--version")
    args = parser.parse_args()
    if args.archive is not None:
        require(args.version, "Archive validation requires a nonempty version.")
        validate_archive(args.archive, args.version)
        print(f"Validated {args.archive.name}")
    else:
        match = VERSION.fullmatch(args.tag) if args.tag is not None else None
        require(args.tag is None or match, f"Invalid release tag: {args.tag}")
        validate_changelog(args.tag)
        if match:
            print(f"channel={match[1] or 'release'}")


if __name__ == "__main__":
    main()
