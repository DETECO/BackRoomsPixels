"""Vincula el HTML, el precargador y los datos de una misma exportación Godot."""
import base64
import hashlib
import json
import sys
from pathlib import Path

out = Path(sys.argv[1])


def digest(path):
    return base64.b64encode(hashlib.sha256(path.read_bytes()).digest()).decode()


def replace_once(source, old, new):
    if source.count(old) != 1:
        raise SystemExit(f"Plantilla Godot incompatible. Revisar {old!r}")
    return source.replace(old, new)


hashes = {name: digest(out / name) for name in ('index.pck', 'index.wasm')}
helper = Path(__file__).with_name('motor.js').read_text()
helper = replace_once(helper, '__GAME_HASHES__', json.dumps(hashes))
script = out / 'index.js'
js = replace_once(script.read_text(), 'return fetch(file).then(function (response)',
                  'return fetchGameFile(file).then(function (response)')
js = replace_once(js, 'function loadFetch(', helper + '\n\tfunction loadFetch(')
# Godot 4.7.2 deja pendiente init si se agotan los reintentos del WASM.
end = '\n\t\t\t\t\t\t});\n\t\t\t\t\t});\n\t\t\t\t}\n\t\t\t\tpreloader.setProgressFunc'
js = replace_once(js, end, end.replace('});', '}, reject);', 1))
# WebKit da GL_INVALID_OPERATION al copiar el framebuffer auxiliar de
# Emscripten al canvas. Presentar directamente al terminar el callback RAF.
js = replace_once(js, 'var GodotDisplayScreen=', r"""
const brpWebKit = /AppleWebKit/.test(navigator.userAgent) &&
    (!/(Chrome|Chromium|Android)\//.test(navigator.userAgent) || /iPhone|iPad|iPod/.test(navigator.userAgent));
var GodotDisplayScreen=""")
js = replace_once(js, 'var contextHandle=GL.createContext(canvas,contextAttributes)',
                  'if(brpWebKit)contextAttributes.renderViaOffscreenBackBuffer=false;'
                  'var contextHandle=GL.createContext(canvas,contextAttributes)')
# El juego ya se renderiza a 360 px. Evitar superficies de salida 3x en móvil.
js = replace_once(js, 'GodotDisplayScreen.hidpi=!!p_hidpi',
                  'GodotDisplayScreen.hidpi=!!p_hidpi&&!(brpWebKit&&window.matchMedia("(pointer: coarse)").matches)')
script.write_text(js)
html = out / 'index.html'
key = digest(script)
# El CRT debe aparecer incluso antes de solicitar el motor.
shell = html.read_text()
root = Path(__file__).resolve().parent.parent
for name in ("marca", "mesa", "senal"):
    folder = "web/crt" if name == "senal" else "ui"
    data = (root / folder / (name + ".webp")).read_bytes()
    shell = shell.replace("@" + name + "@", "data:image/webp;base64," + base64.b64encode(data).decode())
html.write_text(replace_once(shell, 'src="index.js"',
                             f'src="index.js?v={key}" integrity="sha256-{key}"'))
