#!/usr/bin/env python3
"""Tests de bout en bout du systeme Patient + RabbitMQ + QR codes.

Usage :
    python test_bout_en_bout.py [--api URL] [--cdn DIR] [--lien MODELE] [--rabbitmq-api URL]

Prerequis : l'application, RabbitMQ et le consommateur doivent etre demarres.
"""

import argparse
import json
import os
import subprocess
import sys
import time
import urllib.request
import urllib.error
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
VENV_PYTHON = SCRIPT_DIR / "venv" / "bin" / "python"

API_URL = "http://localhost:8080/patient/api/patients"
CDN_DIR = "/usr/local/CDN"
CDN_URL = "http://localhost:7777"
QR_LINK = "http://localhost:7777/patient/{id}"
RABBITMQ_API = "http://localhost:15672/api"
RABBITMQ_AUTH = ("guest", "guest")

passed = 0
failed = 0


def log(label, msg):
    print(f"  [{label}] {msg}")


def test(nom, condition, detail=""):
    global passed, failed
    if condition:
        passed += 1
        log("OK", nom)
    else:
        failed += 1
        log("ECHEC", f"{nom}" + (f" : {detail}" if detail else ""))


def api_get(url, auth=None):
    req = urllib.request.Request(url, headers={"Accept": "application/json"})
    if auth:
        import base64
        cred = base64.b64encode(f"{auth[0]}:{auth[1]}".encode()).decode()
        req.add_header("Authorization", f"Basic {cred}")
    with urllib.request.urlopen(req, timeout=10) as resp:
        return json.loads(resp.read().decode("utf-8"))


def api_post(url, data, content_type="application/x-www-form-urlencoded", auth=None):
    if isinstance(data, dict):
        import urllib.parse
        data = urllib.parse.urlencode(data).encode("utf-8")
    elif isinstance(data, str):
        data = data.encode("utf-8")
    req = urllib.request.Request(url, data=data, method="POST")
    req.add_header("Content-Type", content_type)
    if auth:
        import base64
        cred = base64.b64encode(f"{auth[0]}:{auth[1]}".encode()).decode()
        req.add_header("Authorization", f"Basic {cred}")
    with urllib.request.urlopen(req, timeout=10) as resp:
        return resp.read().decode("utf-8")


def rabbitmq_get(path):
    return api_get(f"{RABBITMQ_API}{path}", auth=RABBITMQ_AUTH)


def rabbitmq_post(path, data):
    return api_post(f"{RABBITMQ_API}{path}", json.dumps(data), "application/json", auth=RABBITMQ_AUTH)


def wait_for_qr(cdn, patient_id, max_wait=15):
    qr = Path(cdn) / "patients" / str(patient_id) / "qrcode" / f"{patient_id}-qrcode.jpg"
    for _ in range(max_wait):
        if qr.is_file() and qr.stat().st_size > 100:
            return True
        time.sleep(1)
    return False


def main():
    global RABBITMQ_API, CDN_DIR, CDN_URL, QR_LINK, API_URL

    parser = argparse.ArgumentParser()
    parser.add_argument("--api", default=API_URL)
    parser.add_argument("--cdn", default=CDN_DIR)
    parser.add_argument("--cdn-url", default=CDN_URL)
    parser.add_argument("--lien", default=QR_LINK)
    parser.add_argument("--rabbitmq-api", default=RABBITMQ_API)
    args = parser.parse_args()

    API_URL = args.api
    CDN_DIR = args.cdn
    CDN_URL = args.cdn_url
    QR_LINK = args.lien
    RABBITMQ_API = args.rabbitmq_api

    print("=== Tests de bout en bout ===\n")

    # --- Test 1 : Connexion consommateur ---
    print("1. Verification de la connexion du consommateur")
    try:
        queue_info = rabbitmq_get("/queues/%2F/patient.qrcode")
        test("File patient.qrcode existe", True)
        consumers = queue_info.get("consumers", 0)
        test("Consommateur connecte", consumers >= 1, f"consumers={consumers}")
    except Exception as e:
        test("Acces RabbitMQ API", False, str(e))

    # --- Test 2 : Liaison ---
    print("\n2. Verification de la liaison exchange -> queue")
    try:
        bindings = rabbitmq_get("/queues/%2F/patient.qrcode/bindings")
        has_binding = any(
            b.get("source") == "hopital.patients" and b.get("routing_key") == "patient.qrcode"
            for b in bindings
        )
        test("Liaison hopital.patients -> patient.qrcode", has_binding)
    except Exception as e:
        test("Liaison", False, str(e))

    # --- Test 3 : Connexion nommee ---
    print("\n3. Verification de la connexion nommee")
    try:
        connections = rabbitmq_get("/connections")
        consommateur_conn = any(
            "autonome-consommateur-qrcode" in (c.get("client_properties", {}).get("connection_name", ""))
            for c in connections
        )
        test("Connexion autonome-consommateur-qrcode", consommateur_conn)
    except Exception as e:
        test("Connexions", False, str(e))

    # --- Test 4 : Creation d'un patient via API ---
    print("\n4. Creation d'un patient de test")
    test_patient_id = None
    try:
        patients_before = api_get(API_URL)
        count_before = len(patients_before)

        form_data = {
            "patient.nom": "TestAutomate",
            "patient.prenom": "Robot",
            "patient.dateNaissance": "2000-01-15",
            "patient.sexe": "M",
            "patient.email": "robot.test@automate.mg",
            "patient.telephone": "034 99 999 99",
            "patient.adresse": "TestVille",
            "patient.id": "0",
        }
        save_url = API_URL.replace("/api/patients", "/patient-save")
        api_post(save_url, form_data)

        patients_after = api_get(API_URL)
        test("Patient cree en base", len(patients_after) > count_before)

        new_patients = [p for p in patients_after if p.get("nom") == "TestAutomate"]
        if new_patients:
            test_patient_id = new_patients[0]["id"]
            log("INFO", f"Patient de test cree avec id={test_patient_id}")

            # Attendre le QR
            qr_ok = wait_for_qr(CDN_DIR, test_patient_id)
            test("QR code genere en moins de 15 s", qr_ok)

            if qr_ok:
                # Verifier le contenu du QR
                sys.path.insert(0, str(SCRIPT_DIR))
                import qrcode_patients as qp
                qr_path = qp.chemin_qrcode(CDN_DIR, test_patient_id)
                contenu = qp.lire_qrcode(qr_path)
                lien_attendu = QR_LINK.replace("{id}", str(test_patient_id))
                test("QR contient le bon lien", contenu == lien_attendu,
                     f"attendu={lien_attendu!r}, lu={contenu!r}")
        else:
            test("Patient retrouve apres creation", False)
    except Exception as e:
        test("Creation patient", False, str(e))

    # --- Test 5 : Modification ---
    print("\n5. Modification du patient de test")
    if test_patient_id:
        try:
            form_data = {
                "patient.id": str(test_patient_id),
                "patient.nom": "TestModifie",
                "patient.prenom": "Robot",
                "patient.dateNaissance": "2000-01-15",
                "patient.sexe": "M",
                "patient.email": "robot.test@automate.mg",
                "patient.telephone": "034 99 999 99",
                "patient.adresse": "ModifVille",
            }
            save_url = API_URL.replace("/api/patients", "/patient-save")
            api_post(save_url, form_data)
            time.sleep(2)

            fiche = Path(CDN_DIR) / "patients" / str(test_patient_id) / "index.html"
            if fiche.is_file():
                contenu_fiche = fiche.read_text(encoding="utf-8")
                test("Fiche contient le nouveau nom", "TestModifie" in contenu_fiche)
            else:
                test("Fiche index.html existe", False)
        except Exception as e:
            test("Modification", False, str(e))

    # --- Test 6 : Message invalide ---
    print("\n6. Message invalide")
    try:
        payload = {
            "properties": {"delivery_mode": 2},
            "routing_key": "patient.qrcode",
            "payload": "pas du json",
            "payload_encoding": "string",
        }
        rabbitmq_post("/exchanges/%2F/hopital.patients/publish", payload)
        time.sleep(2)
        queue_info = rabbitmq_get("/queues/%2F/patient.qrcode")
        ready = queue_info.get("messages_ready", 0)
        test("Message invalide rejete (ready=0)", ready == 0, f"messages_ready={ready}")
    except Exception as e:
        test("Message invalide", False, str(e))

    # --- Test 7 : Suppression ---
    print("\n7. Suppression du patient de test")
    if test_patient_id:
        try:
            delete_url = API_URL.replace("/api/patients", "/patient-delete")
            form_data = {"id": str(test_patient_id)}
            api_post(delete_url, form_data)
            time.sleep(3)

            dossier = Path(CDN_DIR) / "patients" / str(test_patient_id)
            test("Dossier patient supprime", not dossier.exists(),
                 f"dossier existe encore : {dossier}" if dossier.exists() else "")
        except Exception as e:
            test("Suppression", False, str(e))

    # --- Test 8 : CDN accessible ---
    print("\n8. Verification du CDN")
    try:
        patients = api_get(API_URL)
        if patients:
            pid = patients[0]["id"]
            qr_url = f"{CDN_URL}/patients/{pid}/qrcode/{pid}-qrcode.jpg"
            fiche_url = f"{CDN_URL}/patient/{pid}"
            try:
                with urllib.request.urlopen(qr_url, timeout=5) as r:
                    test("CDN QR image accessible", r.status == 200)
            except Exception as e:
                test("CDN QR image", False, str(e))
            try:
                with urllib.request.urlopen(fiche_url, timeout=5) as r:
                    test("CDN fiche patient accessible", r.status == 200)
            except Exception as e:
                test("CDN fiche patient", False, str(e))
        else:
            log("INFO", "Aucun patient en base, CDN non teste.")
    except Exception as e:
        test("CDN", False, str(e))

    # --- Resume ---
    print(f"\n=== Resultat : {passed} OK, {failed} ECHEC ===")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
