# KoSIT-Validator mit Konfiguration für XRechnung 3.0
FROM eclipse-temurin:21-jre

WORKDIR /opt/kosit

# Validator (Maven Central) und XRechnung-Konfiguration (GitHub) herunterladen
ADD https://repo1.maven.org/maven2/org/kosit/validator/1.6.3/validator-1.6.3-standalone.jar validator.jar
ADD https://github.com/itplr-kosit/validator-configuration-xrechnung/releases/download/v2026-08-31/xrechnung-3.0.2-validator-configuration-2026-08-31.zip konfiguration.zip

RUN apt-get update \
 && apt-get install -y --no-install-recommends unzip \
 && rm -rf /var/lib/apt/lists/* \
 && mkdir konfiguration \
 && unzip -q konfiguration.zip -d konfiguration \
 && rm konfiguration.zip

EXPOSE 8080

# Als HTTP-Dienst starten: XML per POST senden, Prüfbericht zurückbekommen
CMD ["java", "-jar", "validator.jar", "-s", "konfiguration/scenarios.xml", "-r", "konfiguration", "-D", "-H", "0.0.0.0", "-P", "8080"]