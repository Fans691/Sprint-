#!/usr/bin/env python3
"""Consommateur RabbitMQ pour la generation des QR codes patients.

Ecoute la file `patient.qrcode` et genere un QR + une fiche statique
pour chaque message recu (CREE, MODIFIE, SUPPRIME).
"""

import argparse
import json
import shutil
import signal
import socket
import sys
import time
import warnings
from datetime import datetime
from pathlib import Path

warnings.filterwarnings("ignore", message="BlockingConnection is deprecated", category=DeprecationWarning)

import pika
import pika.exceptions

import qrcode_patients as qp

# ---------------------------------------------------------------------------
# Configuration par defaut
# ---------------------------------------------------------------------------

HOTE = "localhost"
PORT = 5672
UTILISATEUR = "guest"
MOT_DE_PASSE = "guest"
VHOST = "/"

EXCHANGE = "hopital.patients"
FILE = "patient.qrcode"
CLE_ROUTAGE = "patient.qrcode"

INSTANCE_PORT = 19876


# ---------------------------------------------------------------------------
# Declaration exchange + queue
# ---------------------------------------------------------------------------

def declarer(canal, args):
    canal.exchange_declare(exchange=args.exchange, exchange_type="direct", durable=True)
    canal.queue_declare(queue=args.file, durable=True)
    canal.queue_bind(queue=args.file, exchange=args.exchange, routing_key=args.cle)


# ---------------------------------------------------------------------------
# Traitement d'un message
# ---------------------------------------------------------------------------

def traiter(message: dict, cdn: str, modele_lien: str):
    action = message.get("action", "").upper()
    patient_id = int(message["id"])

    if action == "SUPPRIME":
        dossier = Path(cdn) / "patients" / str(patient_id)
        if dossier.is_dir():
            shutil.rmtree(dossier)
        return "SUPPRIME", f"dossier patient {patient_id} supprime"

    if action not in ("CREE", "MODIFIE"):
        raise ValueError(f"Action inconnue : {action}")

    patient = qp.Patient.depuis_json(message)
    statut, detail = qp.verifier_patient(patient, cdn, modele_lien, force=False)

    if statut == qp.STATUT_ERREUR:
        raise RuntimeError(f"Erreur QR patient {patient_id} : {detail}")

    fiche_mise_a_jour = qp.generer_fiche(patient, cdn)
    label = f"QR {statut}"
    if fiche_mise_a_jour:
        label += ", fiche mise a jour"

    return action, label


# ---------------------------------------------------------------------------
# Callback de reception
# ---------------------------------------------------------------------------

def on_message(canal, methode, proprietes, corps, cdn, modele_lien):
    horodatage = datetime.now().strftime("%H:%M:%S")

    try:
        message = json.loads(corps.decode("utf-8"))
    except (json.JSONDecodeError, UnicodeDecodeError) as e:
        print(f"{horodatage} [REJETE] JSON invalide : {e}")
        canal.basic_reject(delivery_tag=methode.delivery_tag, requeue=False)
        return

    if "id" not in message:
        print(f"{horodatage} [REJETE] Champ 'id' absent du message.")
        canal.basic_reject(delivery_tag=methode.delivery_tag, requeue=False)
        return

    try:
        action, detail = traiter(message, cdn, modele_lien)

        canal.basic_ack(delivery_tag=methode.delivery_tag)

        nom = message.get("prenom", "") + " " + message.get("nom", "")
        patient_id = message["id"]
        print(f"{horodatage} [{action}] patient {patient_id} {nom.strip()} : {detail}")

    except Exception as e:
        requeue = not methode.redelivered
        canal.basic_nack(delivery_tag=methode.delivery_tag, requeue=requeue)
        print(f"{horodatage} [ERREUR] patient {message.get('id', '?')} : {e}"
              + (" (remis en file)" if requeue else " (rejete definitivement)"))


# ---------------------------------------------------------------------------
# Boucle de consommation
# ---------------------------------------------------------------------------

def consommer(args):
    erreur_affichee = False

    while True:
        try:
            params = pika.ConnectionParameters(
                host=args.hote,
                port=args.port,
                virtual_host=args.vhost,
                credentials=pika.PlainCredentials(args.utilisateur, args.mot_de_passe),
                heartbeat=60,
                client_properties={"connection_name": "autonome-consommateur-qrcode"},
            )
            connection = pika.BlockingConnection(params)
            canal = connection.channel()

            declarer(canal, args)

            result = canal.queue_declare(queue=args.file, passive=True)
            en_attente = result.method.message_count

            canal.basic_qos(prefetch_count=1)

            print(f"Consommateur connecte a {args.hote}:{args.port}"
                  + (f" ({en_attente} message(s) en attente)" if en_attente else ""))
            erreur_affichee = False

            canal.basic_consume(
                queue=args.file,
                on_message_callback=lambda ch, m, p, b: on_message(ch, m, p, b, args.cdn, args.lien),
                auto_ack=False,
            )
            canal.start_consuming()

        except pika.exceptions.AMQPError as e:
            if not erreur_affichee:
                print(f"RabbitMQ injoignable ({e}). Nouvelle tentative dans 5 s...")
                erreur_affichee = True
            time.sleep(5)

        except KeyboardInterrupt:
            print("\nConsommateur arrete.")
            try:
                connection.close()
            except Exception:
                pass
            break


# ---------------------------------------------------------------------------
# Instance unique
# ---------------------------------------------------------------------------

_lock_socket = None

def verifier_instance_unique(port):
    global _lock_socket
    _lock_socket = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    try:
        _lock_socket.bind(("127.0.0.1", port))
    except OSError:
        raise SystemExit("Un consommateur est deja lance sur ce poste.")


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

def main():
    parser = argparse.ArgumentParser(description="Consommateur RabbitMQ - QR codes patients")
    parser.add_argument("--hote", default=HOTE)
    parser.add_argument("--port", type=int, default=PORT)
    parser.add_argument("--utilisateur", default=UTILISATEUR)
    parser.add_argument("--mot-de-passe", default=MOT_DE_PASSE)
    parser.add_argument("--vhost", default=VHOST)
    parser.add_argument("--exchange", default=EXCHANGE)
    parser.add_argument("--file", default=FILE)
    parser.add_argument("--cle", default=CLE_ROUTAGE)
    parser.add_argument("--cdn", default=qp.CDN_DIR)
    parser.add_argument("--lien", default=qp.QR_LINK)
    parser.add_argument("--instance-port", type=int, default=INSTANCE_PORT)
    args = parser.parse_args()

    qp.verifier_droits_ecriture(args.cdn)
    qp.installer_htaccess(args.cdn)

    verifier_instance_unique(args.instance_port)

    print("=== Consommateur QR codes patients ===")
    print(f"Exchange : {args.exchange}")
    print(f"File     : {args.file}")
    print(f"CDN      : {args.cdn}")
    print()

    consommer(args)


if __name__ == "__main__":
    main()
