from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

root = Path(__file__).resolve().parent
with ZipFile(root / "YourOnlyHUD.zip", "w", ZIP_DEFLATED) as z:
    for f in sorted((root / "YourOnlyHUD").iterdir()):
        if f.name == "_metadata" or f.suffix == ".gd":
            z.write(f, f.relative_to(root).as_posix())
