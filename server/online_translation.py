"""Online recipe translation (DeepL or LibreTranslate) with local OPUS fallback.

Recipes are sent to the configured provider only while online translation is
enabled. The OPUS engine bundled with Mesa stays as the offline fallback.

Configuration lives in ``data/online-translation.json`` (private, ACL-restricted
like the rest of the family data):

    {"provider": "deepl", "api_key": "DEEPL-API-KEY"}
    {"provider": "deepl", "api_key": "KEY", "endpoint": "https://api.deepl.com/v2/translate"}
    {"provider": "libretranslate", "endpoint": "https://translate.example.org"}

No key or recipe text is written to logs or responses.
"""
import json
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CONFIG = ROOT / 'data' / 'online-translation.json'
SUPPORTED = {'en', 'fr', 'it', 'de', 'pt'}
LANGS = {'en': 'EN', 'fr': 'FR', 'it': 'IT', 'de': 'DE', 'pt': 'PT'}
DEEPL_FREE = 'https://api-free.deepl.com/v2/translate'
DEEPL_PRO = 'https://api.deepl.com/v2/translate'
MAX_BATCH_TEXTS = 50
MAX_BATCH_CHARS = 60000


def config():
    try:
        value = json.loads(CONFIG.read_text(encoding='utf-8-sig'))
    except (OSError, ValueError):
        return {}
    return value if isinstance(value, dict) else {}


def _provider(cfg):
    return str(cfg.get('provider') or '').strip().lower()


def available():
    cfg = config()
    provider = _provider(cfg)
    if provider == 'deepl':
        return bool(cfg.get('api_key'))
    if provider == 'libretranslate':
        return bool(cfg.get('endpoint'))
    return False


def _batches(texts):
    batch, size = [], 0
    for index, text in enumerate(texts):
        if batch and (len(batch) >= MAX_BATCH_TEXTS or size + len(text) > MAX_BATCH_CHARS):
            yield batch
            batch, size = [], 0
        batch.append(index)
        size += len(text)
    if batch:
        yield batch


def _request_json(url, body, headers, timeout=20):
    data = json.dumps(body, ensure_ascii=False).encode('utf-8')
    request = urllib.request.Request(url, data=data, headers={'Content-Type': 'application/json', **headers})
    # Loopback/HTTPS only: ignore any externally configured proxy.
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


def _deepl(cfg, texts, source):
    url = cfg.get('endpoint') or DEEPL_FREE
    if not str(url).startswith('https://'):
        raise ValueError('El traductor online debe usar HTTPS.')
    key = str(cfg.get('api_key') or '')
    if not key:
        raise ValueError('Falta la clave del traductor online.')
    value = _request_json(url, {'text': texts, 'source_lang': LANGS[source], 'target_lang': 'ES'},
                          {'Authorization': 'DeepL-Auth-Key ' + key})
    rows = value.get('translations') if isinstance(value, dict) else None
    if not isinstance(rows, list) or len(rows) != len(texts):
        raise ValueError('El traductor online devolvió una traducción incompleta.')
    return [str(row.get('text') or '') for row in rows]


def _libretranslate(cfg, texts, source):
    endpoint = str(cfg.get('endpoint') or '').rstrip('/')
    if not endpoint.startswith('https://'):
        raise ValueError('El traductor online debe usar HTTPS.')
    headers = {}
    if cfg.get('api_key'):
        headers['Authorization'] = 'Bearer ' + str(cfg['api_key'])
    output = []
    for text in texts:
        value = _request_json(endpoint + '/translate', {'q': text, 'source': source, 'target': 'es', 'format': 'text'}, headers)
        translated = value.get('translatedText') if isinstance(value, dict) else None
        if not isinstance(translated, str):
            raise ValueError('El traductor online devolvió una respuesta no válida.')
        output.append(translated)
    return output


def translate_texts(texts, source):
    if source not in SUPPORTED:
        raise ValueError('Idioma no compatible para la traducción online.')
    cfg = config()
    provider = _provider(cfg)
    if provider == 'deepl':
        call = _deepl
    elif provider == 'libretranslate':
        call = _libretranslate
    else:
        raise ValueError('Proveedor de traducción online no configurado.')
    result = [None] * len(texts)
    for batch in _batches(texts):
        translated = call(cfg, [texts[i] for i in batch], source)
        if len(translated) != len(batch):
            raise ValueError('El traductor online devolvió una traducción incompleta.')
        for index, value in zip(batch, translated):
            result[index] = value
    # Quantities and explicit units always come from the original: if the
    # online translation altered a number, keep the source text for that field.
    from .translation import polish_culinary, restore_numbers
    output = []
    for original, translated in zip(texts, result):
        try:
            output.append(polish_culinary(original, restore_numbers(original, translated, allow_words=True)))
        except ValueError:
            output.append(original)
    return output
