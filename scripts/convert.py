"""Turn the published weights into ONNX, once. Run in the Dockerfile's build stage (or on a developer machine), never in
the running service.

The published files are PyTorch pickles, a format that can run code when it is loaded. This script refuses a file
whose SHA-256 is not the one recorded below (the files as tested on 2026-11-28), loads it once, and writes ONNX, which
the service loads instead. Needs requirements-convert.txt.

The export stamps the time it ran into the file's metadata, so two runs gave two different files. That one field is
blanked before the file is written, so the same weights and the same pinned versions always give the same bytes, and
the SHA-256 printed at the end can be recorded as VELUM_PLATES_SHA256.

    python scripts/convert.py path/to/best.pt                           plates only (the default mode)
    python scripts/convert.py path/to/best.pt path/to/yolov8m-face.pt   plates and faces (BLUR_FACES=true)
"""
import hashlib
import os
import sys

import onnx
from ultralytics import YOLO

EXPECTED = {
    "plates": "c941613a63a2e54f1b4f4f1bc7dba3d2b42f905daf4513b3aeaed25b02a72236",  # dashcam_anonymizer best.pt
    "faces": "219f490a97d5722972e1660725fa7cfab54e46c944b833debc28c2302aa1be93",  # yolo-face yolov8m-face.pt
}


def sha256(path: str) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main() -> None:
    if len(sys.argv) not in (2, 3):
        sys.exit(__doc__)
    for name, path in zip(("plates", "faces"), sys.argv[1:]):
        got = sha256(path)
        if got != EXPECTED[name]:
            sys.exit(f"{path}: SHA-256 {got} is not the recorded one for {name}. Not loaded.")
        out = YOLO(path).export(format="onnx", imgsz=1280, opset=17, simplify=True, dynamic=False)
        model = onnx.load(out)
        for prop in model.metadata_props:
            if prop.key == "date":
                prop.value = ""  # the export time; blanked so the output is the same every run
        target = f"models/{name}.onnx"
        onnx.save(model, target)
        os.remove(out)
        print(f"{target} written, SHA-256 {sha256(target)}")


if __name__ == "__main__":
    main()
