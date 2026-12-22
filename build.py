from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

root = Path(__file__).resolve().parent


def pack(text):
    """Leave out comments and empty lines, which only matter in the source."""
    out, inside = [], False
    for line in text.splitlines():
        # Text in triple quotes is kept as it is.
        if not inside:
            line = line.rstrip()
            if not line or line.lstrip().startswith("#"):
                continue
        if line.count('"""') % 2:
            inside = not inside
        out.append(line)
    return "\n".join(out) + "\n"


with ZipFile(root / "YourOnlyHUD.zip", "w", ZIP_DEFLATED, compresslevel=9) as z:
    for f in sorted((root / "YourOnlyHUD").iterdir()):
        if f.name == "_metadata" or f.suffix == ".gd":
            text = f.read_text(encoding="utf-8")
            # A fixed date makes the same source give the same file.
            info = ZipInfo(f.relative_to(root).as_posix(), (2020, 1, 1, 0, 0, 0))
            info.compress_type = ZIP_DEFLATED
            z.writestr(info, pack(text) if f.suffix == ".gd" else text, compresslevel=9)
