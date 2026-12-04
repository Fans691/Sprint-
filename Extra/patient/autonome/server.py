import binascii
from pathlib import Path
import struct
import sys
import zlib

sys.path.insert(0, str(Path(__file__).resolve().parent / "vendor"))

import qrcode

if len(sys.argv) != 2:
    raise SystemExit("Usage: server.py <patient-id>")

patient_id = sys.argv[1]
if not patient_id.isdigit() or int(patient_id) <= 0:
    raise SystemExit("L'identifiant du patient doit être un entier positif.")

patient_directory = Path("/usr/local/CDN/patient") / patient_id / "qrcode"
patient_directory.mkdir(parents=True, exist_ok=True)
output_file = patient_directory / f"patient{patient_id}.png"

qr_code = qrcode.QRCode(
    error_correction=qrcode.constants.ERROR_CORRECT_H,
    box_size=8,
    border=4,
)
qr_code.add_data(patient_id)
qr_code.make(fit=True)
matrix = qr_code.get_matrix()
scale = qr_code.box_size
width = len(matrix) * scale
scanlines = b"".join(
    b"\x00" + bytes(0 if module else 255 for module in row for _ in range(scale))
    for row in matrix
    for _ in range(scale)
)


def png_chunk(chunk_type, data):
    chunk = chunk_type + data
    return struct.pack(">I", len(data)) + chunk + struct.pack(">I", binascii.crc32(chunk) & 0xFFFFFFFF)


with output_file.open("wb") as image_file:
    image_file.write(b"\x89PNG\r\n\x1a\n")
    image_file.write(png_chunk(b"IHDR", struct.pack(">IIBBBBB", width, width, 8, 0, 0, 0, 0)))
    image_file.write(png_chunk(b"IDAT", zlib.compress(scanlines)))
    image_file.write(png_chunk(b"IEND", b""))

print(f"QR code créé pour le patient {patient_id} : {output_file}")