"""Online recipe translation without accounts, with local OPUS fallback.

Two direct providers, no API key and no registration:

    {"provider": "mymemory"}                      official, 5K chars/day
    {"provider": "mymemory", "email": "a@b.c"}    official, 50K chars/day
    {"provider": "google_web"}                    unofficial Google endpoint

Configuration lives in ``data/online-translation.json`` (private, ACL-restricted
like the rest of the family data). No key or recipe text is written to logs.
"""
import json
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONFIG = ROOT / 'data' / 'online-translation.json'
SUPPORTED = {'en', 'fr', 'it', 'de', 'pt'}
MYMEMORY = 'https://api.mymemory.translated.net/get'
GOOGLE_WEB = 'https://translate.googleapis.com/translate_a/single'


def config():
    try:
        value = json.loads(CONFIG.read_text(encoding='utf-8-sig'))
    except (OSError, ValueError):
        return {}
    return value if isinstance(value, dict) else {}


def _provider(cfg):
    return str(cfg.get('provider') or '').strip().lower()


def available():
    return _provider(config()) in ('mymemory', 'google_web')


def _request_json_get(url, headers=None, timeout=20):
    request = urllib.request.Request(url, headers=headers or {})
    # HTTPS only: ignore any externally configured proxy.
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    try:
        with opener.open(request, timeout=timeout) as response:
            raw = response.read(4_000_001)
    except (OSError, TimeoutError) as exc:
        raise RuntimeError('El traductor online no respondió. Se conserva la traducción local.') from exc
    if len(raw) > 4_000_000:
        raise ValueError('La respuesta del traductor online es demasiado grande.')
    try:
        return json.loads(raw)
    except ValueError as exc:
        raise ValueError('El traductor online devolvió una respuesta no válida.') from exc


def _mymemory(cfg, texts, source):
    email = str(cfg.get('email') or '')
    output = []
    for text in texts:
        params = {'q': text, 'langpair': source + '|es'}
        if email:
            params['de'] = email
        value = _request_json_get(MYMEMORY + '?' + urllib.parse.urlencode(params))
        if not isinstance(value, dict):
            raise ValueError('El traductor online devolvió una respuesta no válida.')
        if value.get('quotaFinished'):
            raise RuntimeError('La cuota diaria del traductor online se ha agotado.')
        if value.get('responseStatus') not in (None, 200):
            raise ValueError('El traductor online rechazó la consulta.')
        data = value.get('responseData')
        translated = data.get('translatedText') if isinstance(data, dict) else None
        if not isinstance(translated, str) or not translated.strip():
            raise ValueError('El traductor online devolvió una traducción vacía.')
        output.append(translated)
    return output


def _google_web(cfg, texts, source):
    # Unofficial Google Translate web endpoint: no key, no registration.
    output = []
    for text in texts:
        params = {'client': 'gtx', 'sl': source, 'tl': 'es', 'dt': 't', 'q': text}
        value = _request_json_get(GOOGLE_WEB + '?' + urllib.parse.urlencode(params))
        try:
            parts = [row[0] for row in value[0]]
        except (IndexError, TypeError):
            raise ValueError('El traductor online devolvió una respuesta no válida.')
        translated = ''.join(part for part in parts if isinstance(part, str))
        if not translated.strip():
            raise ValueError('El traductor online devolvió una traducción vacía.')
        output.append(translated)
    return output


def translate_texts(texts, source):
    if source not in SUPPORTED:
        raise ValueError('Idioma no compatible para la traducción online.')
    cfg = config()
    provider = _provider(cfg)
    if provider == 'mymemory':
        result = _mymemory(cfg, texts, source)
    elif provider == 'google_web':
        result = _google_web(cfg, texts, source)
    else:
        raise ValueError('Proveedor de traducción online no configurado.')
    if len(result) != len(texts):
        raise ValueError('El traductor online devolvió una traducción incompleta.')
    # Quantities and explicit units always come from the original: if the
    # online translation altered a number, keep the source text for that field.
    from .translation import polish_culinary, restore_numbers
    output = []
    for original, translated in zip(texts, result):
        # MyMemory may return non-breaking spaces; normalize them.
        translated = translated.replace('\u00a0', ' ')
        try:
            output.append(polish_culinary(original, restore_numbers(original, translated, allow_words=True)))
        except ValueError:
            output.append(original)
    return output
