# Frankfurt am Main · 1.0.20

Hier ist der Spielcode meiner nativen Mac-App aus dem [YouTube-Kanal von Niklas Hansen](https://www.youtube.com/@niklas.hansen). In diesem Projekt habe ich mit Claude Sonnet angefangen und mit GPT-6.3 Astra in Codex an Frankfurt weitergebaut.

**[Quellcode als ZIP herunterladen](https://github.com/nikisge/frankfurt-am-main/archive/refs/heads/main.zip)** · [Hauptszene](native/spiel.tscn) · [Spiellogik](native/spiel.gd)

## Was ist im Download?

Der Ordner [native](native) enthält die 712 Quelldateien des Godot-Projekts aus **Frankfurt am Main.app, Version 1.0.20, Build 20**. Die Skripte, Shader, Szene und Projekteinstellungen wurden vor der Veröffentlichung byteweise mit dem Spielpaket der App verglichen.

**Du bekommst den Code zum Weiterbauen.** Die komplette Stadt lässt sich aus diesem Download allein nicht starten. Die große Sammlung unter `native/content/` mit Modellen, Texturen, Karten, Animationen, Stimmen und Musik ist wegen offener Weitergaberechte ausgelassen. Die fertige App ist ebenfalls nicht enthalten.

## Wo anfangen?

| Was dich interessiert | Einstieg in den Code |
| --- | --- |
| Wie die Stadt geladen wird | [Spielstart](native/spiel.gd) und [Stadtteile](native/world/district.gd) |
| Wie Passanten reagieren | [Straßenleben](native/street/leben.gd) und [Begegnungen](native/play/begegnung.gd) |
| Wie sich die Autos fahren | [Steuerung](native/play/fahren.gd) und [Fahrphysik](native/play/fahren_physik.gd) |
| Was auf dem Main passiert | [Fluss](native/river/main.gd) und [Schiffsverkehr](native/river/schifffahrt.gd) |
| Wie der Bahnhof funktioniert | [Hauptbahnhof](native/hbf/hauptbahnhof.gd) |
| Wie die Fußball-Challenge funktioniert | [Spielablauf](native/bolz/bolz.gd) und [Ballphysik](native/bolz/ball.gd) |

Du kannst das ZIP entpacken und den Ordner in deinem KI-Codeeditor öffnen. Zum Beispiel kannst du deiner KI diesen Auftrag geben.

> Lies native/bolz/ball.gd und erkläre mir, wie der Ball rollt, abprallt und ein Tor erkannt wird. Schreib in einem separaten Ordner einen kleinen Test für einen Treffer und einen Pfostenschuss. Nutze dafür die vorhandene Ballphysik und lass den Originalcode unverändert.

Mit [Godot](https://godotengine.org/) 4.7.2 lässt sich das Hauptskript auch ohne die Spieldaten prüfen. Im entpackten Ordner mit Godot im Suchpfad ausführen.

```sh
godot --headless --path native --check-only --script res://spiel.gd
```

## Technischer Stand

Die App läuft auf Apple Silicon mit Godot 4.7.2 und Metal. Unter [engine](engine) stehen die drei Änderungen am Godot-Renderer aus der App, die Build-Einstellungen und der zugehörige [Godot-Lizenztext](engine/Godot-LICENSE.txt). [SHA256SUMS](SHA256SUMS) enthält die Prüfsummen der Projektdateien.

Du darfst meinen Spielcode aus diesem Repository für eigene Experimente herunterladen, lokal ausführen und mit oder ohne KI weiterentwickeln. Das Projekt ist ein eigenständiges Experiment von Niklas Hansen ohne Verbindung zu Rockstar Games. Der Code stammt aus meinem eigenen Frankfurt-Projekt.

Die lokale Spielwelt nutzt unter anderem bearbeitete Geodaten von [© OpenStreetMap-Mitwirkenden](https://www.openstreetmap.org/copyright) und dem [Hessischen Landesamt für Bodenmanagement und Geoinformation](https://hvbg.hessen.de/) (LoD2 und DOP20, [Datenlizenz Deutschland – Namensnennung 2.0](https://www.govdata.de/dl-de/by-2-0)). Für das Spiel wurden Koordinaten umgerechnet und Straßen, Gebäude und Ufer vereinfacht.
