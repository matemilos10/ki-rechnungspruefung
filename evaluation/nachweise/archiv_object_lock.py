"""
Nachweis G9/G10: Originale im Archiv sind gegen Löschen und Ändern gesperrt

Zeigt für jede Datei im Archiv die gesperrte Version mit Sperrmodus und
Sperrfrist und versucht dann bei der ersten Datei:
  1. die gesperrte Version zu löschen,
  2. die Sperrfrist zu verkürzen.
Beides muss abgelehnt werden. Am Archiv ändert sich dadurch nichts.

Aufruf im Projektordner (mit aktivierter .venv):
    python evaluation/nachweise/archiv_object_lock.py
Die Ausgabe kann als Nachweis gespeichert werden:
    python evaluation/nachweise/archiv_object_lock.py | tee evaluation/nachweise/archiv_object_lock.txt
"""

import os
from datetime import datetime, timedelta, timezone
from pathlib import Path

import boto3
from botocore.config import Config
from botocore.exceptions import ClientError
from dotenv import load_dotenv

BUCKET = "rechnungsarchiv"


def main() -> None:
    load_dotenv(Path(__file__).resolve().parents[2] / ".env")
    s3 = boto3.client(
        "s3",
        endpoint_url="http://localhost:8333",
        aws_access_key_id=os.environ["S3_ACCESS_KEY"],
        aws_secret_access_key=os.environ["S3_SECRET_KEY"],
        region_name="us-east-1",
        config=Config(s3={"addressing_style": "path"}),
    )

    print(f"Nachweis Object Lock, Bucket {BUCKET}, {datetime.now():%d.%m.%Y %H:%M}\n")
    versionen = s3.list_object_versions(Bucket=BUCKET, Prefix="originale/").get("Versions", [])
    if not versionen:
        raise SystemExit("Im Archiv liegen noch keine Originale.")

    for v in versionen:
        sperre = s3.get_object_retention(Bucket=BUCKET, Key=v["Key"], VersionId=v["VersionId"])["Retention"]
        print(f"{v['Key']}\n  Version {v['VersionId']}, {v['Size']} Bytes, "
              f"Sperre {sperre['Mode']} bis {sperre['RetainUntilDate'].astimezone(timezone.utc):%d.%m.%Y %H:%M} UTC")

    erste = versionen[0]
    print(f"\nVersuche an {erste['Key']}:")

    try:
        s3.delete_object(Bucket=BUCKET, Key=erste["Key"], VersionId=erste["VersionId"])
        print("  Löschen der gesperrten Version: AUSGEFÜHRT (Fehler, Sperre wirkt nicht)")
    except ClientError as e:
        print(f"  Löschen der gesperrten Version: abgelehnt ({e.response['Error']['Code']})")

    try:
        s3.put_object_retention(
            Bucket=BUCKET, Key=erste["Key"], VersionId=erste["VersionId"],
            Retention={"Mode": "COMPLIANCE", "RetainUntilDate": datetime.now(timezone.utc) + timedelta(days=1)},
        )
        print("  Verkürzen der Sperrfrist: AUSGEFÜHRT (Fehler, Sperre wirkt nicht)")
    except ClientError as e:
        print(f"  Verkürzen der Sperrfrist: abgelehnt ({e.response['Error']['Code']})")


if __name__ == "__main__":
    main()
