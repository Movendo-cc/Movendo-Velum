# Movendo Velum

Velum is Latin for a veil. Repository: `movendo-velum`.

A small service that blurs number plates in a photograph of a car. A photo goes in; the same photo comes back with
plates blurred and all metadata removed. It runs on CPU, stores nothing and calls nothing else.

**Plates only by default.** It can blur faces too (`BLUR_FACES=true`), but that is off, and the face model is not
needed to build or run it, until the rights to a face model are settled (see Status).

It is published separately from the Movendo site because it is built on AGPL-licensed work (see Licence).

## Source

This service's source code is at <https://github.com/johnnyrokkit/Movendo-Velum>. Every `/blur` answer carries that
address in `X-Velum-Source`, `/health` reports it, and `GET /source` redirects to it, so a site that uses the service
can show its users where the source is. If you run a changed copy, set `VELUM_SOURCE_URL` to your own source.

## Status: plates ready, switched off by its user; faces not cleared

The plate detection works (see Results). No model weights are in this repository, and none will be.

| Part | Source | Stated licence | How it is used here |
|---|---|---|---|
| Plate model | [varungupta31/dashcam_anonymizer](https://github.com/varungupta31/dashcam_anonymizer), `best.pt` | Code MIT. **No licence is published for the weights file.** Trained with Ultralytics YOLOv8 on Open Images V7. | Used as if under the repository's MIT licence. The author was asked on Nov 28 and Dec 1, 2026 and has not answered. It will be removed or replaced on request. See `ATTRIBUTION.md`. |
| Face model | [akanametov/yolo-face](https://github.com/akanametov/yolo-face), `yolov8m-face.pt` | Repository GPL-3.0. Trained on WIDER FACE. | WIDER FACE is offered for non-commercial research. **Not cleared: faces stay off.** |
| Training library | [Ultralytics](https://github.com/ultralytics/ultralytics) | AGPL-3.0 | None while this module stays AGPL and public. |

## Results

24 real car photographs, CPU only (4 cores), about 1.9 seconds a photo:

- Number plates on the main car: 16 of 16 caught. Nearly every background plate caught.
- Faces (only with `BLUR_FACES=true`): most faces in a crowd caught, down to small ones; side-on and hidden faces are missed.
- Wrong blurs: small ones on 2 of 24 photos (a fog light, a show placard).

Plates only, in a container held to 2 CPUs and 2 GB: about 2.8 seconds a photo, 0.4 GB idle and 1.23 GB after 72
photos in a row, not growing. (With the face model loaded as well it reached 1.94 GB after three photos.)

These were tidy, Commons-style photographs. It has not been measured on photos straight from a phone.
**It will miss some plates, and in the default mode it blurs no faces at all.** A person should still look before a
photo is published, above all one with people in it.

## Use

```
POST /blur      body: image bytes (JPEG, PNG or WebP)      Authorization: Bearer $BLUR_TOKEN
  200  image/jpeg, with X-Blur-Plates, X-Blur-Faces, X-Blur-Dropped, X-Blur-Mode, X-Velum-Source
  401 / 413 / 422 / 5xx  no image
GET  /health    {"ok", "mode", "source"}
GET  /source    redirects to the source code
```

**Any answer other than 200 means the photo was not made safe.** The caller must hold it for a person, never
publish the original. A detection larger than 12% of the photo is treated as a mistake: it is not blurred and is
counted in `X-Blur-Dropped`. `X-Blur-Faces` is always sent, and is `0` in plates-only mode; `X-Blur-Mode` is `plates`
or `plates+faces`, so a caller can tell "no faces found" from "faces not looked for".

Settings: `BLUR_TOKEN` (required; with none set every request is refused), `BLUR_PLATE_THRESHOLD` (0.4),
`BLUR_FACES` (faces are blurred only when this is exactly `true`; then `faces.onnx` must be present),
`BLUR_FACE_THRESHOLD` (0.5), `BLUR_MODELS` (folder holding `plates.onnx`, and `faces.onnx` when faces are on),
`VELUM_SOURCE_URL` (where this copy's source is), `VELUM_PLATES_URL` and `VELUM_PLATES_SHA256` (see Models), `PORT`.

Run it on a private network, reachable only by the service that calls it.

## Models

The published weights are PyTorch pickles, a format that can run code when loaded. The service never loads one.
`scripts/convert.py` checks each file's SHA-256 against the recorded value, loads it once and writes ONNX to
`models/`. The service image installs only `requirements.txt` (onnxruntime, numpy, Pillow, FastAPI) and holds the
plate model: about 780 MB unpacked (`docker image inspect`), the model 175 MB of it. About 100 MB more with the face model.

Where the model comes from. The converted `plates.onnx` is never committed to this repository. Three ways to give it to
a running copy:

- **Built into the image (the default).** `docker build` runs two stages. The first downloads the author's `best.pt`
  from the address in the Dockerfile (`PLATES_PT_URL`), `scripts/convert.py` refuses it unless its SHA-256 is the
  recorded one, and converts it with Ultralytics and CPU-only PyTorch. The second stage, the service, copies across only
  `plates.onnx`: no Ultralytics, PyTorch or pickle in the image that runs, and no address or secret to set. The
  conversion gives the same bytes every time with the pinned versions:
  `plates.onnx` SHA-256 `3b8e943ff95f4f6aad083d0512763c12fa2c8a2bfea5daab1c6b591f999dd8d5` (175,222,896 bytes), which
  can be set as `VELUM_PLATES_SHA256` to have the service check it at start. If the author's download address stops
  working, the build stops; pass `--build-arg PLATES_PT_URL=…` with another copy of the same file (the hash check
  still applies).
- **Fetched at start.** Set `VELUM_PLATES_URL` to an https address the file can be downloaded from (for example a
  signed address of an object in private storage) and `VELUM_PLATES_SHA256` to its SHA-256. `velum/fetch_model.py`
  runs before the service: when no file is on disk it downloads it once, checks the hash, and the service does not
  start if either is missing or wrong. The address is never logged. Not needed with the default build.
- **Already on disk.** Mount a volume at the models folder. It is used as it is, and checked when
  `VELUM_PLATES_SHA256` is set.

To convert by hand instead:

```
pip install torch==2.15.0 --index-url https://download.pytorch.org/whl/cpu
pip install -r requirements-convert.txt
python scripts/convert.py path/to/best.pt                          # plates only
python scripts/convert.py path/to/best.pt path/to/yolov8m-face.pt  # with faces, for BLUR_FACES=true
```

The plate model has two classes, `license` (0) and `face` (1); the service uses only class 0.

## Tests

```
pip install -r requirements.txt pytest httpx
BLUR_TOKEN=test python -m pytest tests
```

## Credits

- Plate model: Varun Gupta, dashcam_anonymizer (see `ATTRIBUTION.md`). Training images: Google Open Images V7.
- Face model (off by default, not shipped or needed): akanametov, yolo-face. Training images: WIDER FACE (Multimedia Laboratory, The Chinese University of Hong Kong).
- YOLOv8: Ultralytics.
- ONNX Runtime (MIT), NumPy (BSD), Pillow (MIT-CMU), FastAPI (MIT).

## Licence

Velum is AGPL-3.0 because the tools it's built on are, and because a privacy tool should stay open. Run a changed
copy as a service and you share the changes too.

GNU Affero General Public License v3.0 (see `LICENSE`). If you run a changed version of this service for others to
use over a network, the AGPL asks you to offer them your source.
