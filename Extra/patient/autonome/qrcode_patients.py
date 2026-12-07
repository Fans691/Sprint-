#!/usr/bin/env python3
"""Module de generation et de verification des QR codes patients.

Utilisable en mode autonome (verification complete) ou importe par le consommateur RabbitMQ.
"""

import argparse
import html
import json
import os
import shutil
import sys
import urllib.request
import urllib.error
from dataclasses import dataclass
from pathlib import Path
from typing import Optional, Tuple

import qrcode
from qrcode.constants import ERROR_CORRECT_M
import numpy as np
import cv2

# ---------------------------------------------------------------------------
# Configuration par defaut (modifiable par options en ligne de commande)
# ---------------------------------------------------------------------------

API_URL = "http://localhost:8080/patient/api/patients"
CDN_DIR = "/usr/local/CDN"
QR_LINK = "http://localhost:7777/patient/{id}"

HTACCESS_DEBUT = "# --- Autonome QR patients (debut) ---"
HTACCESS_FIN = "# --- Autonome QR patients (fin) ---"
HTACCESS_BLOC = """\
{debut}
RewriteEngine On
RewriteBase /
RewriteRule ^patient/([0-9]+)/?$ patients/$1/index.html [L]
{fin}
""".format(debut=HTACCESS_DEBUT, fin=HTACCESS_FIN)


# ---------------------------------------------------------------------------
# Modele Patient
# ---------------------------------------------------------------------------

@dataclass
class Patient:
    id: int
    nom: str
    prenom: str
    date_naissance: str
    sexe: str
    email: str

    @staticmethod
    def depuis_json(d: dict) -> "Patient":
        return Patient(
            id=int(d["id"]),
            nom=d.get("nom", ""),
            prenom=d.get("prenom", ""),
            date_naissance=_convertir_date(d.get("dateNaissance", "")),
            sexe=d.get("sexe", ""),
            email=d.get("email", "") or "",
        )


def _convertir_date(valeur) -> str:
    if valeur is None:
        return ""
    if isinstance(valeur, (int, float)):
        import datetime
        dt = datetime.datetime.fromtimestamp(valeur / 1000)
        return dt.strftime("%Y-%m-%d")
    return str(valeur).strip()


# ---------------------------------------------------------------------------
# Erreur API
# ---------------------------------------------------------------------------

class ApiErreur(Exception):
    pass


def recuperer_patients(api_url: str) -> list:
    try:
        req = urllib.request.Request(api_url, headers={"Accept": "application/json"})
        with urllib.request.urlopen(req, timeout=15) as resp:
            data = json.loads(resp.read().decode("utf-8"))
            return [Patient.depuis_json(d) for d in data]
    except (urllib.error.URLError, json.JSONDecodeError, KeyError) as e:
        raise ApiErreur(f"Impossible de recuperer les patients depuis {api_url} : {e}")


# ---------------------------------------------------------------------------
# Chemins
# ---------------------------------------------------------------------------

def chemin_qrcode(cdn: str, patient_id: int) -> Path:
    return Path(cdn) / "patients" / str(patient_id) / "qrcode" / f"{patient_id}-qrcode.jpg"


def chemin_fiche(cdn: str, patient_id: int) -> Path:
    return Path(cdn) / "patients" / str(patient_id) / "index.html"


# ---------------------------------------------------------------------------
# Generation QR
# ---------------------------------------------------------------------------

def generer_qrcode(lien: str, fichier: Path) -> None:
    fichier.parent.mkdir(parents=True, exist_ok=True)
    qr = qrcode.QRCode(error_correction=ERROR_CORRECT_M, box_size=10, border=4)
    qr.add_data(lien)
    qr.make(fit=True)
    img = qr.make_image(fill_color="black", back_color="white").convert("RGB")
    img.save(str(fichier), "JPEG", quality=95)


# ---------------------------------------------------------------------------
# Lecture QR
# ---------------------------------------------------------------------------

def lire_qrcode(fichier: Path) -> Optional[str]:
    data = np.fromfile(str(fichier), dtype=np.uint8)
    image = cv2.imdecode(data, cv2.IMREAD_GRAYSCALE)
    if image is None:
        return None

    detector = cv2.QRCodeDetector()
    decoded, _, _ = detector.detectAndDecode(image)
    if decoded:
        return decoded

    _, thresh = cv2.threshold(image, 0, 255, cv2.THRESH_BINARY + cv2.THRESH_OTSU)
    decoded, _, _ = detector.detectAndDecode(thresh)
    return decoded if decoded else None


# ---------------------------------------------------------------------------
# Verification d'un patient
# ---------------------------------------------------------------------------

STATUT_OK = "OK"
STATUT_CREE = "CREE"
STATUT_REGENERE = "REGENERE"
STATUT_ERREUR = "ERREUR"


def verifier_patient(
    patient: Patient,
    cdn: str,
    modele_lien: str,
    force: bool,
    cache: Optional[dict] = None,
) -> Tuple[str, str]:
    fichier = chemin_qrcode(cdn, patient.id)
    lien_attendu = modele_lien.replace("{id}", str(patient.id))

    if not force and fichier.is_file():
        cache_key = str(fichier)
        stat = fichier.stat()
        signature = (stat.st_mtime, stat.st_size)
        if cache is not None and cache.get(cache_key) == signature:
            return STATUT_OK, "cache"

        contenu = lire_qrcode(fichier)
        if contenu == lien_attendu:
            if cache is not None:
                cache[cache_key] = signature
            return STATUT_OK, lien_attendu

        statut = STATUT_REGENERE
        detail = f"QR illisible ou mauvais lien ({contenu!r}), regeneration"
    else:
        statut = STATUT_CREE if not fichier.is_file() else STATUT_REGENERE
        detail = "genere"

    generer_qrcode(lien_attendu, fichier)

    contenu = lire_qrcode(fichier)
    if contenu != lien_attendu:
        return STATUT_ERREUR, f"Apres generation, le QR contient {contenu!r} au lieu de {lien_attendu!r}"

    if cache is not None:
        stat = fichier.stat()
        cache[str(fichier)] = (stat.st_mtime, stat.st_size)

    return statut, detail


# ---------------------------------------------------------------------------
# Fiche HTML statique
# ---------------------------------------------------------------------------

def generer_fiche(patient: Patient, cdn: str) -> bool:
    fichier = chemin_fiche(cdn, patient.id)
    qr_path = f"qrcode/{patient.id}-qrcode.jpg"

    contenu = f"""<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Patient #{patient.id} - {html.escape(patient.prenom)} {html.escape(patient.nom)}</title>
<style>
body {{ font-family: Arial, sans-serif; max-width: 600px; margin: 40px auto; padding: 20px; background: #f4f6f9; }}
.card {{ background: #fff; border-radius: 8px; padding: 24px; box-shadow: 0 2px 8px rgba(0,0,0,0.1); }}
h1 {{ color: #2c3e50; font-size: 22px; margin: 0 0 16px; }}
dl {{ display: grid; grid-template-columns: auto 1fr; gap: 8px 16px; }}
dt {{ color: #7f8c8d; font-size: 13px; }}
dd {{ margin: 0; color: #2c3e50; font-weight: 600; }}
img {{ display: block; margin: 20px auto 0; max-width: 200px; border: 1px solid #ddd; border-radius: 6px; }}
</style>
</head>
<body>
<div class="card">
<h1>{html.escape(patient.prenom)} {html.escape(patient.nom)}</h1>
<dl>
<dt>Identifiant</dt><dd>#{patient.id}</dd>
<dt>Date de naissance</dt><dd>{html.escape(patient.date_naissance)}</dd>
<dt>Sexe</dt><dd>{"Feminin" if patient.sexe == "F" else "Masculin"}</dd>
<dt>Email</dt><dd>{html.escape(patient.email) if patient.email else "Non renseigne"}</dd>
</dl>
<img src="{qr_path}" alt="QR code patient #{patient.id}">
</div>
</body>
</html>
"""
    fichier.parent.mkdir(parents=True, exist_ok=True)
    if fichier.is_file() and fichier.read_text(encoding="utf-8") == contenu:
        return False
    fichier.write_text(contenu, encoding="utf-8")
    return True


# ---------------------------------------------------------------------------
# .htaccess
# ---------------------------------------------------------------------------

def installer_htaccess(cdn: str) -> None:
    htaccess = Path(cdn) / ".htaccess"
    if htaccess.is_file():
        contenu = htaccess.read_text(encoding="utf-8")
        if HTACCESS_DEBUT in contenu:
            return
        htaccess.write_text(contenu.rstrip("\n") + "\n\n" + HTACCESS_BLOC, encoding="utf-8")
    else:
        htaccess.write_text(HTACCESS_BLOC, encoding="utf-8")
    print(f"[htaccess] Regles de reecriture installees dans {htaccess}")


# ---------------------------------------------------------------------------
# Droits d'ecriture
# ---------------------------------------------------------------------------

def verifier_droits_ecriture(cdn: str) -> None:
    cdn_path = Path(cdn)
    if not cdn_path.is_dir():
        raise SystemExit(
            f"ERREUR : le dossier CDN {cdn} n'existe pas.\n"
            f"Creez-le avec : sudo mkdir -p {cdn} && sudo chown $USER:$USER {cdn}"
        )
    test_file = cdn_path / ".write-test"
    try:
        test_file.write_text("test")
        test_file.unlink()
    except PermissionError:
        raise SystemExit(
            f"ERREUR : pas de droit d'ecriture dans {cdn}.\n"
            f"Corrigez avec : sudo chown $USER:$USER {cdn}"
        )


# ---------------------------------------------------------------------------
# Nettoyage
# ---------------------------------------------------------------------------

def nettoyer(patients: list, cdn: str) -> int:
    ids = {p.id for p in patients}
    patients_dir = Path(cdn) / "patients"
    removed = 0
    if not patients_dir.is_dir():
        return 0
    for entry in patients_dir.iterdir():
        if entry.is_dir() and entry.name.isdigit():
            if int(entry.name) not in ids:
                shutil.rmtree(entry)
                print(f"[nettoyer] Dossier supprime : {entry}")
                removed += 1
    return removed


# ---------------------------------------------------------------------------
# Mode autonome (main)
# ---------------------------------------------------------------------------

def main():
    parser = argparse.ArgumentParser(description="Verification et generation des QR codes patients")
    parser.add_argument("--api", default=API_URL, help="URL de l'API JSON des patients")
    parser.add_argument("--cdn", default=CDN_DIR, help="Dossier racine du CDN")
    parser.add_argument("--lien", default=QR_LINK, help="Modele de lien QR (avec {id})")
    parser.add_argument("--force", action="store_true", help="Regenerer tous les QR codes")
    parser.add_argument("--nettoyer", action="store_true", help="Supprimer les dossiers des patients absents")
    args = parser.parse_args()

    verifier_droits_ecriture(args.cdn)
    installer_htaccess(args.cdn)

    print(f"API     : {args.api}")
    print(f"CDN     : {args.cdn}")
    print(f"Lien QR : {args.lien}")
    print()

    try:
        patients = recuperer_patients(args.api)
    except ApiErreur as e:
        print(f"ERREUR : {e}", file=sys.stderr)
        sys.exit(1)

    print(f"{len(patients)} patient(s) recupere(s).")
    erreurs = 0
    cache = {}

    for patient in patients:
        statut, detail = verifier_patient(patient, args.cdn, args.lien, args.force, cache)
        label = f"patient {patient.id} {patient.prenom} {patient.nom}"
        print(f"  [{statut}] {label} : {detail}")

        if statut == STATUT_ERREUR:
            erreurs += 1
            continue

        if statut in (STATUT_CREE, STATUT_REGENERE):
            generer_fiche(patient, args.cdn)

    if args.nettoyer:
        nettoyer(patients, args.cdn)

    print()
    if erreurs:
        print(f"{erreurs} erreur(s) detectee(s).")
        sys.exit(1)
    else:
        print("Verification terminee sans erreur.")


if __name__ == "__main__":
    main()
