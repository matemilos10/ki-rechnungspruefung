# Anleitung zum Prüfsystem für Eingangsrechnungen

Diese Anleitung beschreibt für die Mitarbeitenden der Kreditorenbuchhaltung und der Fachbereiche, wie das Prüfsystem arbeitet, was es kann und wo seine Grenzen liegen.

## 1. Was das System macht

Das System nimmt Rechnungen aus dem Rechnungspostfach entgegen, legt das Original unveränderbar im Archiv ab und prüft die Rechnung. Besteht sie alle Prüfungen, bucht das System sie im ERP. Andernfalls wird sie zum Klärfall, und eine Person entscheidet über das weitere Vorgehen. Eine Rechnung mit offenem Punkt wird nie automatisch gebucht.

## 2. Welche Rechnungen verarbeitet werden

Verarbeitet werden E-Rechnungen (XRechnung und ZUGFeRD), PDF-Rechnungen und gescannte Rechnungen. E-Rechnungen werden zusätzlich gegen den Standard geprüft. Dokumente, die keine Rechnung sind, etwa Mahnungen, Gutschriften, Rechnungskorrekturen oder Lieferscheine, prüft das System nicht. Sie werden mit Hinweis auf die Dokumentart an die Kreditorenbuchhaltung weitergeleitet.

## 3. Was geprüft wird

Das System prüft feste Regeln: Lieferant im Lieferantenstamm und nicht gesperrt, mögliche Dublette, Pflichtangaben, Rechenweg, USt-IdNr., Bankverbindung, Bestellbezug, Abgleich mit Bestellung und Wareneingang (Drei-Wege-Abgleich) sowie den Steuersatz je Position. Bei Preisen gilt eine Toleranz: Ein Klärfall entsteht, wenn der Einzelpreis um mehr als 5 Prozent oder der Mehrbetrag einer Position um mehr als 10 Euro über der Bestellung liegt.

## 4. Was das Sprachmodell macht und was nicht

Ein Sprachmodell liest die Angaben aus PDF-Rechnungen und Scans aus, ordnet Rechnungspositionen der Bestellung zu, wenn die feste Regel das nicht kann, und schätzt den Steuersatz anhand von § 12 UStG und Anlage 2 ein. Es entscheidet nicht, ob eine Rechnung gebucht wird. Das entscheiden feste Regeln oder eine Person. Unsicher gelesene Werte werden nicht übernommen, sondern zum Klärfall. Angaben des Sprachmodells sind in der Klärfall-Mail als solche gekennzeichnet.

## 5. Die Klärfall-Mail

Zu jedem Klärfall gibt es genau eine Mail mit der Rechnung im Anhang. Sie nennt die Rechnungsdaten und je Punkt, was aufgefallen ist und was zu tun ist. Die Texte sind feste Bausteine, sie werden nicht vom Sprachmodell formuliert. Erinnerungen gibt es nicht. Eine nicht bearbeitete Rechnung bleibt in Klärung.

## 6. Das Formular

Über den Link in der Mail öffnet sich das Formular. Es gibt drei Möglichkeiten. Freigeben bucht die Rechnung trotz des Befunds, nachdem alle Prüfungen noch einmal gelaufen sind. Korrigieren ist für Werte, die das System falsch gelesen hat. Danach wird die Rechnung neu geprüft und bei Erfolg gebucht, sonst entsteht ein neuer Klärfall mit neuer Mail. Ablehnen bucht die Rechnung nicht. Ein Sprachmodell entwirft ein Schreiben an den Lieferanten, das vor dem Versand geprüft, bearbeitet und freigegeben wird. Jede Entscheidung braucht eine Begründung.

## 7. Regeln für den Link

Der Link ist persönlich, gilt 14 Tage und nur für eine Entscheidung. Gültig ist immer nur der Link aus der neuesten Klärfall-Mail zu einer Rechnung. Der Link wird erst beim Speichern der Entscheidung verbraucht. Wer das Formular vorher schließt, kann ihn erneut öffnen. Der Link darf nicht weitergeleitet werden, weil die Entscheidung der Empfängerin oder dem Empfänger zugeordnet wird.

## 8. Der Klärungsagent

Der Klärungsagent beantwortet Rückfragen zu einer Rechnung im Chat, zum Beispiel zu den Prüfergebnissen, zur Bestellung und zum Wareneingang oder zu früheren Rechnungen des Lieferanten. Er kennt diese Anleitung, die internen Prüfrichtlinien und abgeschlossene Klärfälle ohne die Namen der entscheidenden Personen. Er kann nur lesen, er ändert und bucht nichts. Er gibt keine Empfehlung, ob eine Rechnung freigegeben oder abgelehnt werden soll.

## 9. Grenzen des Systems

Das System prüft nicht, ob ein korrigierter Wert tatsächlich falsch gelesen war. Diese Verantwortung liegt bei der Person, die korrigiert. Die Steuersatz-Einschätzung stützt sich nur auf den Gesetzestext, nicht auf den Umsatzsteuer-Anwendungserlass oder Rechtsprechung. Dubletten mit veränderter Rechnungsnummer werden bei Rechnungen ohne Bestellbezug nicht erkannt. Rechnungen in Fremdwährung werden nicht umgerechnet. E-Rechnungen im Format UBL werden geprüft, aber nicht ausgelesen. Sprachmodelle können sich irren; deshalb sind ihre Angaben gekennzeichnet und gehen bei Unsicherheit an einen Menschen.

## 10. Datenschutz und Nachvollziehbarkeit

Jeder Schritt wird mit Zeitpunkt im Prüfprotokoll festgehalten. Entscheidungen werden der entscheidenden Person zugeordnet, damit sie nachvollziehbar sind. Diese Angabe dient nicht der Leistungsbewertung. Im Klärungsagenten und in der Wissensbasis erscheinen keine Namen entscheidender Personen.
