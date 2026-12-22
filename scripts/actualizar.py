#!/usr/bin/env python3
"""Comprueba que todo lo instalado esté al día Y que las versiones encajen entre sí.

Uso: python3 -I ~/Memoria/sistema/herramientas/actualizar.py [comprobar] [proyecto ...]

Solo lee: no instala, no cambia versiones ni toca tus proyectos (trabaja en copias temporales).
Sin proyectos, usa el backend de referencia de la memoria. Para ACTUALIZAR se usa actualizar.sh,
que llama a este script antes y después de `pacman -Syu`. Nunca cambia versiones fijadas de MCP.
Reglas: ingenieria/compatibilidad-versiones.md. Red usada: PyPI, registro de npm, docs.gradle.org
y HashiCorp (solo nombres de paquetes públicos; nada de tus datos).
"""
import json, os, re, shutil, subprocess, sys, tempfile, time, urllib.request
from pathlib import Path

HOME = Path.home()
MEMORIA = HOME / "Memoria"
_REF = MEMORIA / "ingenieria/referencias/backend-bd-python"
POR_DEFECTO = [_REF] if _REF.is_dir() else [Path.cwd()]
IGNORAR = {"node_modules", ".venv", "venv", ".git", ".terraform", "__pycache__", "dist", "build"}
avisos = []  # (gravedad, texto)


def run(cmd, cwd=None, t=240, solo_out=False):
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, cwd=cwd, timeout=t)
        return r.returncode, (r.stdout if solo_out else r.stdout + r.stderr).strip()
    except (OSError, subprocess.TimeoutExpired) as e:
        return 127, str(e)


def web(url, t=30):
    req = urllib.request.Request(url, headers={"User-Agent": "actualizar-local"})
    return urllib.request.urlopen(req, timeout=t).read().decode("utf-8", "ignore")


def pon(grav, txt):
    avisos.append((grav, txt))
    print(f"  [{grav}] {txt}")


def v(s):  # "1.2.3-x" -> (1,2,3)
    return tuple(int(x) for x in re.findall(r"\d+", s.split("-")[0])[:3])


def archivos(raiz, patron):
    for dp, dn, fn in os.walk(raiz):
        dn[:] = [d for d in dn if d not in IGNORAR]
        for f in fn:
            if re.fullmatch(patron, f):
                yield Path(dp) / f


def sistema():
    print("\n== Sistema (pacman) ==")
    c, o = run(["checkupdates"])
    if c == 2:
        print("  Al día.")
    elif c == 0:
        n = o.count("\n") + 1
        vig = [l for l in o.splitlines() if re.match(r"(jdk\d*-openjdk|maven|rustup|terraform|tflint|trivy|gitleaks|osv-scanner|nodejs|python|docker|linux-cachyos[\w-]*|intellij-idea-oss|obsidian|glab)\s", l)]
        pon("aviso", f"{n} paquetes pendientes. Vigilados: {', '.join(l.split()[0] + ' ' + l.split()[-1] for l in vig) or 'ninguno'}")
        print("  Aplicar: respaldo de configuración y luego `sudo pacman -Syu` (nunca -Sy). Reiniciar y comprobar barra, pantallas y touchpad.")
    else:
        pon("error", f"checkupdates falló: {o[:120]}")


def fuera_de_pacman():
    print("\n== Fuera de pacman ==")
    c, o = run(["rustup", "check"])
    print("  rustup:", " | ".join(o.splitlines()[:2]) if c == 0 else o[:100])
    if "Update available" in o:
        pon("aviso", "hay toolchain de Rust nuevo (`rustup update`)")
    c, o = run(["pipx", "list", "--json"])
    if c == 0:
        for nom, d in json.loads(o).get("venvs", {}).items():
            actual = d["metadata"]["main_package"]["package_version"]
            try:
                ult = json.loads(web(f"https://pypi.org/pypi/{nom}/json"))["info"]["version"]
            except Exception as e:
                ult = None
            estado = "al día" if ult == actual else f"nueva {ult}" if ult else "sin dato"
            print(f"  pipx {nom} {actual}: {estado}")
            if ult and ult != actual:
                pon("aviso", f"{nom} {actual} → {ult} (`pipx upgrade {nom}`; PyPI no firma como pacman)")
    reglas = HOME / ".cache/semgrep-reglas"
    if reglas.is_dir():
        dias = int((time.time() - min(f.stat().st_mtime for f in reglas.glob("*.yml"))) / 86400)
        print(f"  reglas de semgrep: {dias} días")
        if dias > 30:
            pon("aviso", "reglas de semgrep con más de 30 días; volver a bajarlas de semgrep.dev/c/p/<nombre> y validar con `semgrep --validate`")
    c, nodev = run(["node", "-v"])
    sv = next(iter(Path("/usr/lib/node_modules/npm/node_modules/semver").glob("index.js")), None)
    pines = set()
    for cfg in (HOME / ".config/opencode/opencode.json", HOME / ".codex/config.toml", HOME / ".gemini/config/mcp_config.json"):
        if cfg.exists():
            pines |= set(re.findall(r"((?:@[\w.-]+/)?[\w.-]+)@(\d+\.\d+\.\d+)", cfg.read_text(errors="ignore")))
    for pkg, ver in sorted(pines):
        if pkg in ("npm",):
            continue
        c, ult = run(["npm", "view", pkg, "version"])
        c2, eng = run(["npm", "view", f"{pkg}@{ver}", "engines.node"])
        ok = ""
        if sv and eng and c2 == 0:
            _, r = run(["node", "-e", "console.log(require(process.argv[1]).satisfies(process.argv[2],process.argv[3]))", str(sv), nodev, eng])
            ok = f" | Node {nodev} {'cumple' if r == 'true' else 'NO cumple'} `{eng}`"
            if r != "true":
                pon("error", f"MCP {pkg}@{ver} exige Node `{eng}` y tienes {nodev}")
        print(f"  MCP fijado {pkg}@{ver}: última {ult if c == 0 else '?'}{ok}")
        if c == 0 and ult != ver:
            pon("aviso", f"MCP {pkg}: fijado {ver}, última {ult}. Cambiarlo a mano y a la vez en Claude, agy, Codex y OpenCode (sistema/agentes-y-mcp.md); no se toca solo.")


def java_gradle(proy):
    props = list(archivos(proy, r"gradle-wrapper\.properties"))
    if not props:
        return
    c, o = run(["java", "-version"])
    m = re.search(r'version "(\d+)', o)
    if not m:
        return
    mayor = int(m.group(1))
    try:
        t = re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", web("https://docs.gradle.org/current/userguide/compatibility.html")))
        tabla = {int(a): b for a, b in re.findall(r"\b(\d{2}) (\d+\.\d+(?:\.\d+)?) \2 and after", t)}
    except Exception as e:
        tabla = {}
    for p in props:
        g = re.search(r"gradle-([\d.]+)-", p.read_text())
        if not g:
            continue
        minimo = tabla.get(mayor)
        if minimo is None:
            print(f"  Gradle {g.group(1)} con Java {mayor}: no pude leer la tabla de compatibilidad (revisar a mano)")
        elif v(g.group(1)) < v(minimo):
            pon("error", f"{p.parent.parent.parent.name}: Gradle {g.group(1)} no admite Java {mayor} (mínimo {minimo}); subir Gradle o usar otro JDK en ese proyecto")
        else:
            print(f"  Gradle {g.group(1)} con Java {mayor}: compatible (mínimo {minimo})")


def terraform(proy):
    tfs = list(archivos(proy, r".*\.tf"))
    if not tfs:
        return
    c, o = run(["terraform", "version"])
    inst = re.search(r"v(\d+\.\d+\.\d+)", o)
    try:
        ult = json.loads(web("https://checkpoint-api.hashicorp.com/v1/check/terraform"))["current_version"]
    except Exception:
        ult = "?"
    print(f"  Terraform instalado {inst.group(1) if inst else '?'}; publicada {ult}")
    for f in tfs:
        for req in re.findall(r'required_version\s*=\s*"([^"]+)"', f.read_text(errors="ignore")):
            mm = re.fullmatch(r">=\s*([\d.]+)", req.strip())
            if mm and inst:
                if v(inst.group(1)) < v(mm.group(1)):
                    pon("error", f"{f.name}: exige Terraform {req} y tienes {inst.group(1)}")
                else:
                    print(f"  {f.name}: required_version {req} cumplido")
            else:
                print(f"  {f.name}: required_version `{req}` (evaluar a mano)")


def python_proy(proy):
    for rq in archivos(proy, r"requirements.*\.txt"):
        print(f"  {rq.relative_to(proy)}")
        py = ".".join(map(str, sys.version_info[:2]))
        with tempfile.TemporaryDirectory(dir=HOME / ".cache") as d:
            actual, ultimas = Path(d, "a.txt"), Path(d, "b.in")
            nombres = []
            for l in rq.read_text().splitlines():
                m = re.match(r"\s*([A-Za-z0-9_.\-]+(?:\[[^\]]+\])?)", l)
                if m and not l.lstrip().startswith(("#", "-")):
                    nombres.append(m.group(1))
            ultimas.write_text("\n".join(nombres))
            c1, o1 = run(["uv", "pip", "compile", str(rq), "--no-build", "-q", "--python-version", py])
            if c1:
                pon("error", f"{rq.name}: las versiones fijadas NO se resuelven juntas: {o1.splitlines()[-1][:140] if o1 else ''}")
                continue
            actual.write_text(o1)
            c2, o2 = run(["uv", "pip", "compile", str(ultimas), "--no-build", "-q", "--python-version", py])
            if c2:
                pon("error", f"{rq.name}: las ÚLTIMAS versiones no son compatibles entre sí: {o2.splitlines()[-1][:140] if o2 else ''}")
            else:
                pin = lambda txt: {m[0].lower(): m[1] for m in re.findall(r"^([A-Za-z0-9_.\-]+)==([\w.]+)", txt, re.M)}
                a, b = pin(o1), pin(o2)
                dif = [f"{k} {a[k]}→{b[k]}" for k in a if k in b and a[k] != b[k]]
                print(f"    últimas versiones compatibles entre sí: sí; cambian {len(dif)} de {len(a)}")
                if dif:
                    pon("aviso", f"{rq.name}: podrían subir {', '.join(dif[:8])}{'…' if len(dif) > 8 else ''}. Subir de una en una y correr pruebas (regla 4)")
            c3, o3 = run(["pip-audit", "-r", str(actual), "--no-deps", "--disable-pip", "-f", "json", "--progress-spinner", "off"], solo_out=True)
            try:
                n = sum(len(x.get("vulns", [])) for x in json.loads(o3)["dependencies"])
            except Exception:
                n = None
            if n:
                pon("error", f"{rq.name}: {n} avisos de seguridad en lo que resuelven las versiones fijadas (pip-audit)")
            else:
                print("    pip-audit sobre la lista completa resuelta:", "0 avisos" if n == 0 else "no se pudo leer")


def node_proy(proy):
    for pj in archivos(proy, r"package\.json"):
        print(f"  {pj.relative_to(proy)}")
        pkg = json.loads(pj.read_text())
        with tempfile.TemporaryDirectory(dir=HOME / ".cache") as d:
            for etapa in ("fijadas", "últimas"):
                w = Path(d, etapa); w.mkdir()
                p = json.loads(json.dumps(pkg)); p.pop("scripts", None)
                if etapa == "fijadas":
                    for l in ("package-lock.json",):
                        if (pj.parent / l).exists():
                            shutil.copy(pj.parent / l, w / l)
                else:
                    for sec in ("dependencies", "devDependencies"):
                        p[sec] = {k: "latest" for k in p.get(sec, {})}
                (w / "package.json").write_text(json.dumps(p))
                c, o = run(["npm", "install", "--package-lock-only", "--ignore-scripts", "--no-audit", "--no-fund", "--legacy-peer-deps=false"], cwd=w)
                if c:
                    lin = [l for l in o.splitlines() if re.search(r"ERESOLVE|Could not resolve|peer|Found:|Conflicting", l)][:4]
                    pon("error", f"{pj.parent.name}: las versiones {etapa} NO son compatibles entre sí (npm): {' / '.join(x.strip()[:110] for x in lin) or o[-140:]}")
                elif etapa == "últimas":
                    lock = json.loads((w / "package-lock.json").read_text())["packages"]
                    nuevas = {k: lock.get(f"node_modules/{k}", {}).get("version", "?") for k in {**pkg.get("dependencies", {}), **pkg.get("devDependencies", {})}}
                    print(f"    últimas versiones compatibles entre sí: sí ({len(nuevas)} paquetes directos)")
                    dif = [f"{k} {pkg.get('dependencies', {}).get(k) or pkg.get('devDependencies', {}).get(k)}→{n}" for k, n in nuevas.items()]
                    pon("aviso", f"{pj.parent.name}: resolución con `latest`: {', '.join(dif[:8])}{'…' if len(dif) > 8 else ''}. Leer migración de mayores nuevos con context7 y correr lint, tipos, pruebas y compilación antes de fijar (regla 3 y 4)")
                else:
                    print("    versiones fijadas: compatibles entre sí: sí")


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "aplicar":
        sys.exit("Este script solo comprueba. Para actualizar usa actualizar.sh aplicar")
    rest = sys.argv[2:] if len(sys.argv) > 1 and sys.argv[1] == "comprobar" else sys.argv[1:]
    proys = [Path(p).expanduser().resolve() for p in rest] or POR_DEFECTO
    (HOME / ".cache").mkdir(exist_ok=True)
    sistema()
    fuera_de_pacman()
    for p in proys:
        print(f"\n== Proyecto {p} ==")
        if not p.is_dir():
            pon("error", f"{p} no existe"); continue
        python_proy(p); node_proy(p); java_gradle(p); terraform(p)
    print("\n== Resumen ==")
    for g in ("error", "aviso"):
        print(f"  {g}: {sum(1 for a in avisos if a[0] == g)}")
    sys.exit(1 if any(a[0] == "error" for a in avisos) else 0)


if __name__ == "__main__":
    main()
