# Attribution

## Plate model

- **Author:** Varun Gupta.
- **Source:** <https://github.com/varungupta31/dashcam_anonymizer> (`best.pt`).
- **What it is:** a YOLOv8 number-plate detector, trained with Ultralytics YOLOv8 (AGPL-3.0) on Google's Open Images V7
  (annotations CC BY 4.0).
- **Licence:** the repository's code is MIT. **No licence is published for the weights file itself.**
- **How Velum uses it:** as if the weights were under the repository's MIT licence. That is our assumption, not the
  author's statement.
- **Contact:** the author was written to on Nov 28, 2026 and again on Dec 1, 2026, asking for a licence for the weights.
  No answer had come by Dec 5, 2026.
- **On request:** if the author, or anyone with rights in the model, asks, the model will be removed or replaced.
  Write to hello@movendo.cc.
- **Not in this repository:** neither the original weights nor the converted ONNX file is committed or published
  here. The Dockerfile downloads the author's file from the address the author publishes (`setup.sh` in
  dashcam_anonymizer), checks it against the recorded SHA-256 and converts it inside the build, so the converted file
  exists only in the built image (see the README, Models).

## Face model (off by default, not used)

akanametov, yolo-face (GPL-3.0), trained on WIDER FACE, which is offered for non-commercial research. Not cleared, so
`BLUR_FACES` stays off and the file is not needed to build or run the service.

## Libraries

Ultralytics YOLOv8 (AGPL-3.0, used only to convert the weights), ONNX Runtime (MIT), NumPy (BSD), Pillow (MIT-CMU),
FastAPI (MIT).
