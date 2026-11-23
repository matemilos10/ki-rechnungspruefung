"""
Archiv in SeaweedFS einrichten (einmalig, kann wiederholt werden)

Legt den Bucket "rechnungsarchiv" mit Object Lock an. Object Lock schaltet
die Versionierung automatisch ein. Workflow 1 legt jedes Original mit
Sperrmodus COMPLIANCE und dem Datum aus app.rechnungen.aufbewahren_bis ab.
Bis zu diesem Datum kann die Version weder gelöscht noch die Sperre
verkürzt werden. Ein Löschbefehl ohne Versionsangabe setzt nur eine
Löschmarkierung, die gesperrte Version bleibt erhalten.

Aufruf im Projektordner (mit aktivierter .venv):
    python skripte/archiv_einrichten.py
"""

import os
from pathlib import Path

import boto3
from botocore.config import Config
from botocore.exceptions import ClientError
from dotenv import load_dotenv

BUCKET = "rechnungsarchiv"


def main() -> None:
    load_dotenv(Path(__file__).resolve().parent.parent / ".env")
    s3 = boto3.client(
        "s3",
        endpoint_url="http://localhost:8333",
        aws_access_key_id=os.environ["S3_ACCESS_KEY"],
        aws_secret_access_key=os.environ["S3_SECRET_KEY"],
        region_name="us-east-1",
        config=Config(s3={"addressing_style": "path"}),
    )

    vorhanden = {b["Name"] for b in s3.list_buckets().get("Buckets", [])}
    if BUCKET in vorhanden:
        print(f"Bucket {BUCKET} ist bereits vorhanden.")
    else:
        s3.create_bucket(Bucket=BUCKET, ObjectLockEnabledForBucket=True)
        print(f"Bucket {BUCKET} mit Object Lock angelegt.")

    try:
        sperre = s3.get_object_lock_configuration(Bucket=BUCKET)["ObjectLockConfiguration"]
    except ClientError:
        sperre = {}
    versionierung = s3.get_bucket_versioning(Bucket=BUCKET).get("Status")

    print(f"Object Lock:   {sperre.get('ObjectLockEnabled', 'NICHT aktiv')}")
    print(f"Versionierung: {versionierung or 'NICHT aktiv'}")
    if sperre.get("ObjectLockEnabled") != "Enabled" or versionierung != "Enabled":
        raise SystemExit("Fehler: Der Bucket ist nicht gegen Löschen geschützt.")
    print("Archiv ist bereit.")


if __name__ == "__main__":
    main()
