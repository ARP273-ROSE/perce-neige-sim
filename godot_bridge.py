"""Bridge entre le sim Python v1.9.1 et le viewer Godot 3D.

Lance Godot en sous-processus en mode CLIENT (--client) et stream l'état
physique du sim via UDP localhost:7777. Le viewer Godot affiche la vue
3D FPV depuis le cockpit du conducteur, synchronisée avec le sim Python.

Mode standalone (multiplateforme) :
    Le viewer 3D est livré sous forme d'un binaire EXPORTÉ (engine +
    projet embarqués) dans bundled_godot/ à côté du sim Python :
      - Linux x86_64 : bundled_godot/perce_neige_3d.x86_64
      - Windows      : bundled_godot/perce_neige_3d.exe
      - macOS        : bundled_godot/perce_neige_3d.app/Contents/MacOS/perce_neige_3d
    PyInstaller bundle ce dossier dans la distrib finale → l'utilisateur
    n'a RIEN à installer (ni Godot, ni le projet 3D).

Mode dev (fallback) :
    Si le binaire bundled n'existe pas mais qu'un Godot system + projet
    source est dispo, on utilise ceux-là pour permettre le développement.

Usage :
    bridge = GodotBridge(bundled_dir="/path/to/perce-neige-sim/bundled_godot")
    bridge.start()
    bridge.send_state({...})
    bridge.stop()
"""

from __future__ import annotations

import json
import re
import os
import secrets
import shutil
import socket
import subprocess
import sys
from pathlib import Path
from typing import Optional



def lister_adaptateurs_vulkan(sortie: Optional[str] = None) -> list:
    """Adaptateurs Vulkan dans l'ordre de l'énumération (celui de
    ``--gpu-index``) : liste de (rang, type, nom). ``sortie`` : texte de
    ``vulkaninfo --summary`` (tests) ; sinon lancé s'il est présent
    (installé avec les pilotes sous Windows, paquet vulkan-tools sous Linux).
    Liste vide si rien n'est lisible."""
    if sortie is None:
        exe = shutil.which("vulkaninfo")
        if exe is None and os.name == "nt":
            cand = Path(os.environ.get("SystemRoot", r"C:\Windows")) / "System32" / "vulkaninfo.exe"
            exe = str(cand) if cand.is_file() else None
        if exe is None:
            return []
        try:
            r = subprocess.run([exe, "--summary"], capture_output=True, text=True, timeout=8,
                               creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
            sortie = r.stdout or ""
        except (OSError, subprocess.SubprocessError):
            return []
    out = []
    rang = None
    typ = ""
    nom = ""
    for ligne in sortie.splitlines():
        m = re.match(r"\s*GPU(\d+)\s*:", ligne)
        if m:
            if rang is not None:
                out.append((rang, typ, nom))
            rang, typ, nom = int(m.group(1)), "", ""
            continue
        if rang is None:
            continue
        m2 = re.match(r"\s*deviceType\s*=\s*(?:PHYSICAL_DEVICE_TYPE_)?(\w+)", ligne)
        if m2:
            typ = m2.group(1)
        m3 = re.match(r"\s*deviceName\s*=\s*(.+?)\s*$", ligne)
        if m3:
            nom = m3.group(1)
    if rang is not None:
        out.append((rang, typ, nom))
    return out


def indice_adaptateur(voulu: str, adaptateurs: list) -> Optional[int]:
    """Rang du premier adaptateur du type voulu (INTEGRATED_GPU, DISCRETE_GPU),
    jamais un rendu logiciel (CPU) ; None s'il n'y en a pas."""
    for rang, typ, _nom in adaptateurs:
        if typ == voulu:
            return rang
    return None

class GodotBridge:
    DEFAULT_PORT = 7777

    def __init__(
        self,
        bundled_dir: str | Path | None = None,
        dev_project_dir: str | Path | None = None,
        port: int = DEFAULT_PORT,
    ) -> None:
        # bundled_dir : où chercher le binaire exporté standalone
        # dev_project_dir : projet source Godot pour fallback dev
        self.bundled_dir = Path(bundled_dir).expanduser().resolve() if bundled_dir else None
        self.dev_project_dir = Path(dev_project_dir).expanduser().resolve() if dev_project_dir else None
        self.port = port
        self._port_base = port
        # Jeton de séance : chaque paquet UDP (aller et retour) le porte ; un
        # autre programme de la machine ne peut plus piloter la 3D ni simuler
        # ses boutons (audit du 14/11/2026)
        self.jeton = secrets.token_hex(12)
        # Qualité 3D : « auto » = le viewer détecte la machine et s'ajuste
        # en direct ; high / medium / low = forcée (menu Affichage du sim)
        self.quality = "auto"
        # Décor haute définition : auto / oui / non (menu Affichage du sim),
        # lu par la 3D au lancement (PerfManager.decor_hd)
        self.decor_hd = "auto"
        # Carte graphique (menu Affichage, 21/11/2026) : « auto » = celle que
        # la 3D choisit (la dédiée d'abord) ; « integree » = le circuit
        # graphique du processeur (pour un PC dont la carte dédiée plante) ;
        # « dediee » = la carte dédiée, imposée. Lu au lancement de la 3D.
        self.carte_gpu = "auto"
        # Repli après un plantage ou un gel de la 3D (posé par le sim) :
        # 0 = réglages choisis, 1 = qualité « low », 2 = « low » en OpenGL
        self.secours = 0
        # Dernier message reçu de la 3D (horloge monotone) et nombre de
        # messages depuis le lancement : sert à la vigie de gel du sim.
        self.t_dernier_message = 0.0
        self.messages_recus = 0
        self._proc: Optional[subprocess.Popen] = None
        self._sock: Optional[socket.socket] = None
        self._addr = ("127.0.0.1", port)
        # Retour de la vue 3D (port + 1) : boutons du pupitre 3D, mode
        # skieur. Sans lui, cliquer le pupitre de la 3D ne faisait que
        # montrer le geste (retour d'un utilisateur du 07/10/2026).
        self._rsock: Optional[socket.socket] = None
        self._xid: Optional[int] = None      # fenêtre X11 du viewer (Linux)
        # Posé par stop() : si un start() est encore en cours dans un autre
        # thread (grâce de spawn ~1,6 s), il verra le flag à sa sortie et
        # tuera lui-même le process au lieu de le laisser zombie en fenêtre
        # séparée (race F4 pressé deux fois rapidement).
        self._abort = False
        # Résolution du binaire à utiliser (cache)
        self._resolved_cmd: Optional[list] = None
        # Dossier de données : pack_hd.py y installe le pack haute définition
        self.donnees: Optional[Path] = None
        self.pack_en_service = False       # le viewer lancé a reçu le pack
        # Fichier de log : capture stderr du viewer + diagnostic de lancement,
        # car le sim PyInstaller tourne sans console (console=False) → c'est le
        # seul moyen de savoir POURQUOI la vue 3D n'a pas démarré.
        import tempfile
        self._logfile = Path(tempfile.gettempdir()) / "perce_neige_3d.log"

    def _bundled_binary_path(self) -> Optional[Path]:
        """Retourne le chemin du binaire exporté standalone selon la plateforme,
        ou None s'il n'existe pas dans bundled_dir.
        """
        if self.bundled_dir is None or not self.bundled_dir.is_dir():
            return None
        if sys.platform.startswith("win"):
            cand = self.bundled_dir / "perce_neige_3d.exe"
        elif sys.platform == "darwin":
            # L'export macOS de Godot nomme l'app d'après le projet
            # (« Perce-Neige Simulator 3D.app ») : on prend la première
            # .app du dossier et l'exécutable de son Contents/MacOS
            # (renommer l'exécutable casserait sa signature).
            cand = self.bundled_dir / "perce_neige_3d.app" / "Contents" / "MacOS" / "perce_neige_3d"
            if not cand.is_file():
                for app in sorted(self.bundled_dir.glob("*.app")):
                    exes = sorted(p for p in (app / "Contents" / "MacOS").glob("*")
                                  if p.is_file())
                    if exes:
                        cand = exes[0]
                        break
        else:  # linux + autres unix
            import platform
            arm = platform.machine().lower() in ("aarch64", "arm64")
            cand = self.bundled_dir / ("perce_neige_3d.arm64" if arm
                                       else "perce_neige_3d.x86_64")
        if not cand.is_file():
            return None
        if not sys.platform.startswith("win"):
            _rendre_lancable(cand)
        return cand

    @staticmethod
    def _find_godot_executable() -> Optional[str]:
        """Cherche le binaire Godot installé sur la machine.
        - Essaie d'abord le PATH du processus (cas standard).
        - Sur Windows, fallback : lit le PATH utilisateur du registre +
          emplacements connus (~/Documents/Godot, paquet winget). Ce
          fallback couvre le cas où launch.bat est lancé depuis un
          Explorer.exe qui hérite d'un PATH antérieur à l'install Godot
          (les variables utilisateur ne se propagent pas aux processus
          déjà lancés).
        - Préfère un .exe Godot direct au wrapper .cmd, car CreateProcess
          sur Windows ne sait pas spawner un .cmd sans shell=True.
        """
        found = shutil.which("godot")
        if found:
            return found
        if not sys.platform.startswith("win"):
            return None
        candidate_dirs: list[Path] = []
        try:
            import winreg
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Environment") as key:
                user_path, _ = winreg.QueryValueEx(key, "Path")
            for entry in user_path.split(";"):
                entry = entry.strip().strip('"')
                if entry:
                    candidate_dirs.append(Path(os.path.expandvars(entry)))
        except (OSError, ImportError, FileNotFoundError):
            pass
        home = Path.home()
        candidate_dirs.extend([
            home / "Documents" / "Godot",
            home / "AppData" / "Local" / "Microsoft" / "WinGet" / "Packages" /
                "GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe",
        ])
        for d in candidate_dirs:
            if not d.is_dir():
                continue
            # Préférence 1 : .exe Godot principal (exclut le binaire console)
            exes = sorted(
                p for p in d.glob("Godot*.exe")
                if p.is_file() and "console" not in p.name.lower()
            )
            if exes:
                return str(exes[-1])  # tri lexico → version la plus récente en dernier
            # Préférence 2 : wrapper .cmd / .bat
            for name in ("godot.cmd", "godot.bat", "godot.exe"):
                cand = d / name
                if cand.is_file():
                    return str(cand)
        return None

    @staticmethod
    def _platform_engine_args() -> list:
        """Arguments moteur imposés par la plateforme d'affichage.

        Linux : le sim force Qt sur XWayland (xcb) en session Wayland, car
        c'est la seule configuration où la fenêtre du viewer peut être
        embarquée dans la vue cabine. Godot doit alors sortir en X11 lui
        aussi : une fenêtre Godot native Wayland n'a pas de XID, donc
        `xdotool search --pid` ne la trouve pas et la 3D s'ouvre dans une
        fenêtre séparée au lieu d'être intégrée.
        """
        if not sys.platform.startswith("linux"):
            return []
        if os.environ.get("QT_QPA_PLATFORM") == "xcb" and os.environ.get("WAYLAND_DISPLAY"):
            # embarquée sous XWayland : sans V-Sync, plafonnée à 60 i/s — la
            # présentation synchronisée d'une fenêtre reparentée y attend
            # sans fin (KDE Wayland + NVIDIA, 13/10/2026 : carte saturée à
            # 100 %, 1 i/s, bureau qui rame ; sans V-Sync : fluide, 14 %)
            return ["--display-driver", "x11", "--disable-vsync", "--max-fps", "60"]
        if (os.environ.get("QT_QPA_PLATFORM") == "xcb"
                or not os.environ.get("WAYLAND_DISPLAY")):
            return ["--display-driver", "x11"]
        return []

    def _args_utilisateur(self) -> list:
        """Arguments du jeu après « -- » : décor HD choisi, carte graphique, puis pack HD."""
        d = self.decor_hd if self.decor_hd in ("auto", "oui", "non") else "auto"
        carte = ["--carte=integree"] if self.carte_gpu == "integree" else []
        # (la 3D est en français sauf demande contraire)
        langue = ["--langue=en"] if getattr(self, "anglais", False) else []
        return [f"--decor-hd={d}", *langue, *carte, *self._args_pack()]

    def _args_carte(self) -> list:
        """Arguments moteur pour la carte graphique choisie (avant « -- »).

        Godot prend d'office la carte dédiée ; ``--gpu-index`` désigne un
        adaptateur Vulkan par son rang, celui que liste ``vulkaninfo``. Pour
        « intégrée » sans liste lisible, repli en OpenGL (le pilote choisit,
        souvent la puce du processeur sur un portable). Jamais de rendu
        logiciel (llvmpipe) : injouable.
        """
        if self.carte_gpu not in ("integree", "dediee"):
            return []
        voulu = "INTEGRATED_GPU" if self.carte_gpu == "integree" else "DISCRETE_GPU"
        idx = indice_adaptateur(voulu, lister_adaptateurs_vulkan())
        if idx is not None:
            return ["--gpu-index", str(idx)]
        if self.carte_gpu == "integree":
            return ["--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3"]
        return []

    def _args_pack(self) -> list:
        """Argument du pack haute définition, s'il est installé dans le profil."""
        if self.donnees is None:
            return []
        import pack_hd
        pret = pack_hd.dossier_si_pret(self.donnees)
        self.pack_en_service = pret is not None
        return [f"--pack-hd={pret}"] if pret is not None else []

    def _resolve_command(self, engine_args: Optional[list] = None) -> Optional[list]:
        """Retourne la cmdline complète à exécuter, ou None si rien trouvé.
        Préfère le binaire exporté standalone, fallback sur Godot system + projet.

        ``engine_args`` : arguments moteur Godot insérés AVANT le ``--`` (p.ex.
        ``["--rendering-method", "gl_compatibility"]`` pour forcer le rendu
        OpenGL sur une machine sans Vulkan).
        """
        eng = [*self._platform_engine_args(), *(engine_args or [])]
        if not engine_args:
            eng += self._args_carte()
        # 1. Binaire bundled exporté
        bundled = self._bundled_binary_path()
        if bundled is not None:
            return [str(bundled), *eng, "--", "--client", f"--port={self.port}",
                    f"--quality={self.qualite_effective()}", f"--jeton={self.jeton}", *self._args_utilisateur()]
        # 2. Fallback dev : godot system + projet source.
        #    Désactivé en mode frozen (exe PyInstaller distribué) : on ne va
        #    pas chercher un Godot*.exe dans des dossiers inscriptibles par
        #    l'utilisateur depuis une appli installée — le bundled est la
        #    seule source légitime chez l'utilisateur final.
        if getattr(sys, "frozen", False):
            return None
        if self.dev_project_dir and self.dev_project_dir.is_dir():
            sys_godot = self._find_godot_executable()
            if sys_godot is not None:
                return [sys_godot, "--path", str(self.dev_project_dir),
                        *eng, "--", "--client", f"--port={self.port}",
                        f"--quality={self.qualite_effective()}", f"--jeton={self.jeton}", *self._args_utilisateur()]
        return None

    def qualite_effective(self) -> str:
        """Qualité transmise à la 3D : celle du menu, ou « low » en repli."""
        return "low" if self.secours >= 1 else self.quality

    def code_sortie(self) -> Optional[int]:
        """Code de sortie du viewer s'il est mort, None s'il tourne (ou
        s'il n'a jamais été lancé)."""
        if self._proc is None:
            return None
        return self._proc.poll()

    def journal_fin(self, lignes: int = 30) -> str:
        """Les dernières lignes du journal du viewer ('' s'il n'y en a pas)."""
        try:
            with open(self._logfile, "rb") as f:
                f.seek(0, 2)
                f.seek(max(0, f.tell() - 8000))
                texte = f.read().decode("utf-8", "replace").splitlines()[1:]
            return "\n".join(texte[-lignes:])
        except OSError:
            return ""

    @property
    def logfile(self) -> Path:
        """Chemin du log de diagnostic du viewer 3D (le sim PyInstaller
        tourne sans console : c'est le seul canal de diagnostic)."""
        return self._logfile

    def log(self, msg: str) -> None:
        """Écrit une ligne dans le log de diagnostic. Public : le sim y
        journalise aussi l'embarquement de la fenêtre (SetParent), sinon un
        échec d'intégration est totalement muet côté utilisateur."""
        self._log(msg)

    def _log(self, msg: str) -> None:
        try:
            with open(self._logfile, "a", encoding="utf-8") as f:
                f.write(msg + "\n")
        except OSError:
            pass

    @staticmethod
    def _child_env() -> Optional[dict]:
        """Environnement du viewer 3D.

        Linux et macOS gelés (PyInstaller, AppImage — 2026-10-03) : le
        lanceur de PyInstaller place SES bibliothèques en tête de
        LD_LIBRARY_PATH / DYLD_LIBRARY_PATH, et l'enfant en hérite. Le
        viewer Godot chargeait alors les copies embarquées (libstdc++,
        libX11… d'AlmaLinux 9) à la place de celles du système, qui vont
        avec le pilote Mesa — plantage immédiat (signal 11). PyInstaller
        garde la valeur d'origine dans <NOM>_ORIG : on la remet."""
        if not getattr(sys, "frozen", False) or sys.platform.startswith("win"):
            return None
        env = dict(os.environ)
        for var in ("LD_LIBRARY_PATH", "DYLD_LIBRARY_PATH"):
            orig = env.pop(var + "_ORIG", None)
            if orig is not None:
                env[var] = orig
            else:
                env.pop(var, None)
        # variables Qt/Python du processus parent : sans objet pour Godot
        for var in ("QT_PLUGIN_PATH", "QML2_IMPORT_PATH", "PYTHONHOME", "PYTHONPATH"):
            env.pop(var, None)
        return env

    def _spawn(self, cmd: list, grace_s: float = 1.6) -> bool:
        """Lance ``cmd`` et attend ``grace_s`` pour détecter une mort précoce
        (échec d'init du driver Vulkan/OpenGL → sortie en ~1 s). Retourne True
        si le process est encore vivant après le délai (et stocke self._proc),
        False sinon (process déjà mort, ou échec de spawn).
        """
        import time
        try:
            # journal borné : au-delà de 1 Mo, on repart de zéro
            if self._logfile.exists() and self._logfile.stat().st_size > 1_000_000:
                self._logfile.write_text("")
        except OSError:
            pass
        try:
            logf = open(self._logfile, "ab")
        except OSError:
            logf = subprocess.DEVNULL
        try:
            proc = subprocess.Popen(
                cmd,
                stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL,
                stderr=logf,
                # Sous `pythonw.exe`, qui n'a pas de console, lancer un
                # sous-processus en ouvre brievement une : une fenetre noire
                # qui clignote sur le bureau. Le drapeau n'existe que sous
                # Windows, vaut zero ailleurs, et n'empeche pas le moteur 3D
                # d'afficher la sienne — il ne concerne que la console.
                creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0),
                env=self._child_env(),
            )
        except (FileNotFoundError, OSError, PermissionError) as e:
            self._log(f"[spawn] échec lancement : {e}\n  cmd={cmd}")
            if logf is not subprocess.DEVNULL:
                try:
                    logf.close()
                except OSError:
                    pass
            return False
        # Le child a hérité du descripteur stderr : notre copie parent peut
        # (et doit) être fermée tout de suite, sinon on fuit un fd par
        # lancement du viewer.
        if logf is not subprocess.DEVNULL:
            try:
                logf.close()
            except OSError:
                pass
        deadline = time.monotonic() + grace_s
        while time.monotonic() < deadline:
            if proc.poll() is not None:
                self._log(
                    f"[spawn] viewer 3D mort en <{grace_s}s (rc={proc.returncode})\n"
                    f"  cmd={cmd}\n  → tentative de fallback rendu si dispo")
                return False
            time.sleep(0.1)
        self._proc = proc
        return True

    # ------------------------------------------------------------------ #
    # Subprocess management
    # ------------------------------------------------------------------ #

    def is_available(self) -> tuple[bool, str]:
        """Vérifie si on PEUT lancer Godot. Retourne (ok, raison_si_pas_ok).
        Mode normal (utilisateur final) : binaire bundled embarqué dans la
        distribution PyInstaller → toujours dispo. Mode dev : fallback sur
        Godot system + projet source.
        """
        cmd = self._resolve_command()
        if cmd is not None:
            return True, ""
        bundled = self._bundled_binary_path()
        has_dev_proj = self.dev_project_dir is not None and self.dev_project_dir.is_dir()
        sys_godot = self._find_godot_executable()
        if sys.platform.startswith("win"):
            bin_name = "perce_neige_3d.exe"
            install_hint = "godotengine.org/download/windows (Godot 4.6 Standard)"
        elif sys.platform == "darwin":
            bin_name = "perce_neige_3d.app"
            install_hint = "godotengine.org/download/macos (Godot 4.6 Standard)"
        else:
            bin_name = "perce_neige_3d.x86_64"
            install_hint = "godotengine.org/download/linux (Godot 4.6 Standard)"
        bundled_loc = str(self.bundled_dir) if self.bundled_dir else "<non configuré>"
        if bundled is None and not has_dev_proj and sys_godot is None:
            msg = (
                f"Viewer 3D indisponible — ni binaire bundlé, ni Godot installé.\n"
                f"  • Binaire bundlé attendu : {bundled_loc}/{bin_name} (absent)\n"
                f"  • Godot system (fallback dev) : pas dans le PATH\n"
                f"  • Projet 3D source : {self.dev_project_dir or '<absent>'}\n"
                f"→ Installer Godot 4.6 : {install_hint}"
            )
        elif bundled is None and has_dev_proj and sys_godot is None:
            msg = (
                f"Viewer 3D indisponible — projet trouvé ({self.dev_project_dir}) "
                f"mais Godot pas dans le PATH.\n"
                f"→ Installer Godot 4.6 : {install_hint}"
            )
        elif bundled is None and not has_dev_proj and sys_godot is not None:
            msg = (
                f"Viewer 3D indisponible — Godot trouvé ({sys_godot}) "
                f"mais aucun projet 3D source.\n"
                f"→ Le projet source vit dans godot_project/ du repo "
                f"perce-neige-sim, ou builder le binaire bundlé via build_godot_viewer."
            )
        else:
            msg = (
                f"Viewer 3D indisponible — état inattendu "
                f"(bundled={bundled}, dev_proj={has_dev_proj}, godot={sys_godot})"
            )
        return False, msg

    def _choisir_port(self) -> None:
        """Prend la première paire de ports UDP libre (état, retour). Un viewer resté d'un plantage
        tenait le port : le nouveau ne recevait rien et se fermait au bout de 30 s, pendant que nos
        paquets gardaient l'ancien en vie. Sur un autre port, l'ancien n'entend plus rien : il se
        ferme tout seul."""
        for p in range(self._port_base, self._port_base + 40, 2):
            sockets = []
            try:
                for q in (p, p + 1):
                    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                    sockets.append(s)
                    s.bind(("127.0.0.1", q))
            except OSError:
                continue
            finally:
                for s in sockets:
                    s.close()
            if p != self._port_base:
                self._log(f"[start] port UDP {self._port_base} occupé, viewer sur {p}")
            self.port = p
            self._addr = ("127.0.0.1", p)
            return
        self._log(f"[start] aucun port UDP libre à partir de {self._port_base}")

    def start(self) -> bool:
        """Démarre Godot en mode --client. Retourne True si OK.
        Si False : aucune exception, le sim continue avec la vue cabine
        procédurale Python (aucune régression).
        """
        if self.is_running():
            return True
        self._abort = False
        self._choisir_port()
        cmd = self._resolve_command()
        if cmd is None:
            ok, reason = self.is_available()
            self._log(f"[start] indisponible : {reason}")
            print(f"[GodotBridge] Viewer 3D non disponible — {reason}")
            print(f"[GodotBridge] → Fallback : vue cabine procédurale Python")
            return False

        # Deux tentatives :
        #  1. rendu par défaut du projet (Forward+ / Vulkan) — qualité maximale
        #     (SDFGI, brouillard volumétrique) sur les machines compatibles.
        #  2. si le viewer meurt aussitôt (pas de Vulkan : Intel HD ancien,
        #     drivers absents, machine virtuelle…), relance en rendu OpenGL
        #     "Compatibility" qui tourne quasiment partout. On perd quelques
        #     effets avancés mais la vue 3D s'affiche.
        attempts = [
            ("Forward+/Vulkan (défaut)", None),
            ("OpenGL Compatibility (fallback)",
             ["--rendering-method", "gl_compatibility",
              "--rendering-driver", "opengl3"]),
        ]
        # repli après deux plantages ou gels : directement en OpenGL
        if self.secours >= 2:
            attempts = attempts[1:]
        started = False
        for label, eng_args in attempts:
            c = self._resolve_command(engine_args=eng_args) if eng_args else cmd
            if c is None:
                continue
            self._log(f"[start] tentative : {label}")
            if self._spawn(c):
                self._resolved_cmd = c
                self.t_dernier_message = 0.0
                self.messages_recus = 0
                started = True
                self._log(f"[start] OK ({label}, PID={self._proc.pid})")
                break

        if not started:
            print(f"[GodotBridge] Lancement viewer 3D échoué (Vulkan ET OpenGL)")
            print(f"[GodotBridge] → voir {self._logfile}")
            print(f"[GodotBridge] → Fallback : vue cabine procédurale Python")
            return False

        # stop() a été appelé pendant la grâce de spawn (l'utilisateur a
        # quitté la vue 3D avant la fin du lancement) → on tue le viewer
        # qu'on vient de démarrer au lieu de le laisser orphelin.
        if self._abort:
            self._log("[start] abandonné pendant le lancement → stop()")
            self.stop()
            return False

        # Crée le socket UDP de send
        if self._sock is None:
            self._sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
            self._sock.setblocking(False)
        if self._rsock is None:
            try:
                rs = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
                rs.bind(("127.0.0.1", self.port + 1))
                rs.setblocking(False)
                self._rsock = rs
            except OSError as e:
                self._log(f"[start] retour UDP {self.port + 1} indisponible : {e}")
        mode = "bundled" if self._bundled_binary_path() else "dev"
        print(f"[GodotBridge] Viewer 3D lancé ({mode}, PID={self._proc.pid}, UDP {self.port})")
        # Linux : la fenêtre X11 est cherchée ICI, dans le fil de lancement
        # (xdotool est un sous-processus ; appelé du fil Qt à 4 Hz, il
        # saccadait tout le lancement) ; find_window_id_once() la relit.
        if sys.platform.startswith("linux"):
            self._xid = self.find_window_id(timeout_s=20.0)
        return True

    def tuer(self) -> None:
        """Tue le viewer sur-le-champ (gel), sans rien attendre ni toucher
        aux sockets : appelable depuis un autre fil. Le sim voit ensuite le
        viewer mort et applique la même suite qu'après un plantage."""
        proc = self._proc
        if proc is None:
            return
        try:
            proc.kill()
        except Exception:
            pass

    def stop(self) -> None:
        self._abort = True
        self._xid = None
        if self._proc is not None:
            proc = self._proc
            self._proc = None
            try:
                proc.terminate()
            except Exception:
                pass

            # l'attente (jusqu'à 2,5 s si Godot ne répond pas à SIGTERM) se
            # fait hors du fil de l'interface, qui ne gèle plus
            def _achever() -> None:
                try:
                    proc.wait(timeout=1.5)
                except subprocess.TimeoutExpired:
                    try:
                        proc.kill()
                        proc.wait(timeout=1.0)
                    except Exception:
                        pass
                except Exception:
                    pass
            import threading
            threading.Thread(target=_achever, name="godot-stop", daemon=True).start()
            print(f"[GodotBridge] Godot arrêté")
        if self._sock is not None:
            try:
                self._sock.close()
            except Exception:
                pass
            self._sock = None
        if self._rsock is not None:
            try:
                self._rsock.close()
            except Exception:
                pass
            self._rsock = None

    def poll_messages(self) -> list:
        """Messages de la vue 3D (une ligne JSON par paquet, port + 1) :
        {"pupitre": nom, "enfonce": bool}, {"skieur_basculer": true},
        {"skieur_conduire": true}, {"skieur_etat": [dedans, retenue, écoute]}.
        Non bloquant."""
        out: list = []
        if self._rsock is None:
            return out
        for _ in range(64):
            try:
                data, _src = self._rsock.recvfrom(65535)    # (télémesure des remontées : plusieurs Ko)
            except (BlockingIOError, OSError):
                break
            try:
                d = json.loads(data.decode("utf-8").strip())
            except (ValueError, UnicodeDecodeError):
                continue
            # (paquet d'un autre programme : pas le jeton de cette séance)
            if isinstance(d, dict) and d.pop("jeton", None) == self.jeton:
                out.append(d)
        if out:
            import time
            self.t_dernier_message = time.monotonic()
            self.messages_recus += len(out)
        return out

    def is_running(self) -> bool:
        if self._proc is None:
            return False
        return self._proc.poll() is None

    def find_window_xid(self, timeout_s: float = 4.0) -> int | None:
        """Alias historique de find_window_id (X11 seul)."""
        return self.find_window_id(timeout_s=timeout_s)

    def find_window_id(self, timeout_s: float = 4.0) -> int | None:
        """Cherche le handle natif de la fenêtre Godot.

        Multiplateforme :
          - Linux X11 : XID via `xdotool search --pid`
          - Windows   : HWND via `EnumWindows + GetWindowThreadProcessId`
                        (utilise ctypes, aucune dépendance externe)
          - macOS : non supporté → retourne None

        Sous Wayland, une fenêtre Godot native n'a pas de XID : c'est pour
        cela que le sim bascule sur XWayland au démarrage (voir
        `_force_x11_if_wayland`) et que `_platform_engine_args` impose
        `--display-driver x11` à Godot. Sans ça on retombe ici sur None et
        la 3D s'affiche dans une fenêtre séparée.

        Le handle retourné est compatible avec `QWindow.fromWinId(int)`
        sur la plateforme courante. Bloquant jusqu'à timeout_s (poll ~10 Hz).
        """
        if self._proc is None:
            return None
        import time
        deadline = time.monotonic() + timeout_s
        pid = self._proc.pid

        if sys.platform.startswith("win"):
            return _find_hwnd_for_pid(pid, deadline)

        if sys.platform.startswith("linux"):
            if shutil.which("xdotool") is None:
                return None
            while time.monotonic() < deadline:
                try:
                    out = subprocess.check_output(
                        ["xdotool", "search", "--pid", str(pid),
                         "--onlyvisible", "--name", "Perce-Neige"],
                        stderr=subprocess.DEVNULL,
                    ).decode().strip()
                    if out:
                        return int(out.splitlines()[-1])
                except subprocess.CalledProcessError:
                    pass
                time.sleep(0.10)
            return None

        # macOS et autres : non supporté pour l'embedding
        return None

    def find_window_id_once(self) -> int | None:
        """Recherche du handle natif de la fenêtre en UNE seule passe, SANS
        bloquer (ni sleep, ni timeout). Destiné à être appelé en boucle par
        un QTimer côté sim pour ne jamais geler l'UI. Retourne le handle ou
        None si pas (encore) trouvé."""
        if self._proc is None or self._proc.poll() is not None:
            return None
        pid = self._proc.pid
        if sys.platform.startswith("win"):
            return _enum_hwnd_for_pid(pid)
        if sys.platform.startswith("linux"):
            return self._xid          # trouvée par start(), dans son fil
        return None

    # ------------------------------------------------------------------ #
    # State streaming
    # ------------------------------------------------------------------ #

    def send_state(self, state: dict) -> None:
        """Envoie un dict d'état physique en JSON via UDP. Non-bloquant.
        Champs attendus côté Godot :
          s, v, direction, doors_open, trip_started, finished,
          tension_dan, power_kw, speed_cmd, lights_head, lights_cabin,
          emergency, rame2 (bool), active_fault (str optionnel)
        """
        if self._sock is None or not self.is_running():
            return
        try:
            payload = (json.dumps({**state, "jeton": self.jeton}, separators=(",", ":")) + "\n").encode("utf-8")
            self._sock.sendto(payload, self._addr)
        except (BlockingIOError, OSError):
            # Buffer plein ou socket fermé : on ignore (next frame réessaiera)
            pass


def _rendre_lancable(binaire: Path) -> None:
    """Le viewer doit pouvoir s'exécuter : droit d'exécution (perdu par un
    artefact ou une archive extraite sans ses attributs) et, sous macOS, sans
    l'attribut de quarantaine hérité du .dmg téléchargé — l'application
    Godot imbriquée n'est signée qu'ad hoc, Gatekeeper refuserait de la
    lancer depuis le programme. Best effort : rien ne casse si c'est refusé."""
    try:
        mode = binaire.stat().st_mode
        if not mode & 0o100:
            binaire.chmod(mode | 0o755)
    except OSError:
        pass
    if sys.platform == "darwin":
        app = next((p for p in binaire.parents if p.suffix == ".app"), None)
        try:
            subprocess.run(["xattr", "-dr", "com.apple.quarantine",
                            str(app or binaire)], capture_output=True, timeout=20)
        except Exception:
            pass


def _enum_hwnd_for_pid(target_pid: int) -> int | None:
    """UNE passe EnumWindows (non bloquante). Renvoie le HWND top-level
    visible appartenant à `target_pid` dont le titre contient "Perce-Neige"
    (la dernière si plusieurs — Godot crée parfois une splash + main window),
    ou None. ctypes seulement, dispo sur tout Python Windows."""
    import ctypes
    import ctypes.wintypes as wt

    user32 = ctypes.windll.user32
    EnumWindowsProc = ctypes.WINFUNCTYPE(wt.BOOL, wt.HWND, wt.LPARAM)
    found: list[int] = []

    def _cb(hwnd: int, _lparam: int) -> bool:
        if not user32.IsWindowVisible(hwnd):
            return True
        pid = wt.DWORD()
        user32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
        if pid.value == target_pid:
            # Filtre : titre contient "Perce-Neige" pour éviter de tomber
            # sur une splash invisible ou une window utilitaire de Godot.
            length = user32.GetWindowTextLengthW(hwnd)
            if length > 0:
                buf = ctypes.create_unicode_buffer(length + 1)
                user32.GetWindowTextW(hwnd, buf, length + 1)
                if "Perce-Neige" in buf.value:
                    found.append(hwnd)
        return True   # continue l'énumération

    user32.EnumWindows(EnumWindowsProc(_cb), 0)
    return found[-1] if found else None


def _find_hwnd_for_pid(target_pid: int, deadline: float) -> int | None:
    """Cherche le HWND d'une fenêtre top-level appartenant à `target_pid`,
    en pollant jusqu'à `deadline` (time.monotonic()). Retourne None si rien
    trouvé avant l'échéance."""
    import time
    while time.monotonic() < deadline:
        hwnd = _enum_hwnd_for_pid(target_pid)
        if hwnd is not None:
            return int(hwnd)
        time.sleep(0.10)
    return None


def physics_to_state_dict(tr, st=None) -> dict:
    """Helper : convertit un objet TrainPhysics du sim Python en dict
    compatible avec le StateReceiver Godot. Robuste aux champs manquants.
    """
    out = {
        "s": float(getattr(tr, "s", 0.0)),
        # Élasticité du câble (2026-10-04) : s = position de la POULIE
        # (codeur) ; chaque rame s'en écarte de el_x1 / el_x2 (m, le long
        # de SA voie, + = vers la gare haute).
        "el_x1": float(getattr(st, "el_x1", 0.0)) if st is not None else 0.0,
        # vitesse élastique de la rame : l'écran Pro-face de la 3D affiche
        # v + el_v1 comme le pupitre du PC (retour d'utilisateur, 11/10/2026 : « les
        # vitesses de l'écran Pro-face ne sont pas rigoureusement celles du
        # pupitre » — la 3D n'avait pas el_v1)
        "el_v1": float(getattr(st, "el_v1", 0.0)) if st is not None else 0.0,
        "el_x2": float(getattr(st, "el_x2", 0.0)) if st is not None else 0.0,
        "v": float(getattr(tr, "v", 0.0)),
        "direction": int(getattr(tr, "direction", 1)),
        # État VISUEL des vantaux (calé sur le clip sonore), pas l'interlock :
        # le viewer ne fait que dessiner, et il fermait les portes 11 s avant
        # le bruit de fermeture (retour d'essai 2026-09-27).
        "doors_open": bool(getattr(tr, "doors_visual_open",
                                   getattr(tr, "doors_open", False))),
        "trip_started": bool(getattr(tr, "trip_started", False)) if not hasattr(st, "trip_started") else bool(getattr(st, "trip_started", False)),
        "finished": bool(getattr(tr, "finished", False)),
        "tension_dan": float(getattr(tr, "cable_tension_dan", getattr(tr, "tension_dan", 0.0))),
        "power_kw": float(getattr(tr, "motor_power_kw", getattr(tr, "power_kw", 0.0))),
        "speed_cmd": float(getattr(tr, "speed_cmd", 0.0)),
        "lights_head": bool(getattr(tr, "lights_head", False)),
        # Éclairage du tunnel (touche J du sim PC, 2026-10-03)
        "tunnel_lights": bool(getattr(st, "tunnel_lights", True)) if st is not None else True,
        "lights_cabin": bool(getattr(tr, "lights_cabin", True)),
        "emergency": bool(getattr(tr, "emergency", False) or getattr(tr, "electric_stop", False)),
        # Rame pilotée (1 = voie gauche dans l'évitement Abt, 2 = voie
        # droite). SANS ce champ, le viewer 3D restait figé sur son défaut
        # « rame 1 » : en choisissant rame 2 au menu, la 2D mettait bien le
        # conducteur à droite et l'autre cabine à gauche, mais la 3D
        # croisait du mauvais côté et attachait le mauvais brin de câble —
        # rames 1 et 2 inversées entre les deux vues (retour d'essai
        # 2026-08-03).
        "rame2": bool(int(getattr(tr, "number", 1)) == 2),
        # Remplissage : la cabine 3D affiche autant de passagers (avec
        # skis, bâtons, surfs) — retour d'essai 2026-09-27.
        "pax_car1": int(getattr(tr, "pax_car1", 0)),
        "pax_car2": int(getattr(tr, "pax_car2", 0)),
        "ghost_pax": int(getattr(st, "ghost_pax", 0)) if st is not None else 0,
        # Câble rompu (Défi ou panne) : la 3D casse et détend le câble,
        # arrête la machinerie et fige l'autre rame là où son parachute
        # l'a clouée (retour d'essai 2026-10-01).
        "cable_rupture": bool(getattr(tr, "cable_rupture", False)),
        # Pupitre de la cabine 3D (écran Pro-face, voyants ; 06/10/2026)
        "horn": bool(getattr(tr, "horn", False)),
        "arret_elec": bool(getattr(tr, "electric_stop", False)),
        # champignon URGENCE seul (« emergency » ci-dessus inclut l'arrêt
        # électrique pour le freinage : les DEUX champignons s'enfonçaient
        # au clic d'un seul — retour d'utilisateur, 11/10/2026)
        "urgence": bool(getattr(tr, "emergency", False)),
        "ready": bool(getattr(tr, "ready", False)),
        "ghost_ready": bool(getattr(st, "ghost_ready", True)) if st is not None else True,
        "maint_brake": bool(getattr(tr, "maint_brake", False)),
        "brake": float(getattr(tr, "brake", 0.0)),
    }
    if st is not None and getattr(tr, "cable_rupture", False):
        out["ghost_s"] = float(getattr(st, "ghost_s", 0.0))
    # Panne courante si le sim Python l'expose
    fault = getattr(st, "active_fault", None) if st is not None else None
    if fault:
        out["active_fault"] = str(fault)
    return out
