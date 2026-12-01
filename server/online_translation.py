"""Online recipe translation with local OPUS fallback.

Providers without any account (direct, no API key, no registration):

    {"provider": "mymemory"}                      official, 5K chars/day
    {"provider": "mymemory", "email": "a@b.c"}    official, 50K chars/day
    {"provider": "google_web"}                    unofficial Google endpoint

Providers with a recurring free tier (need an API key):

    {"provider": "azure",  "api_key": "AZURE-KEY", "region": "westeurope"}
    {"provider": "google", "api_key": "GOOGLE-KEY"}
    {"provider": "deepl",  "api_key": "DEEPL-KEY"}          (1M one-time credit)
    {"provider": "libretranslate", "endpoint": "https://translate.example.org"}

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
LANGS = {'en': 'EN', 'fr': 'FR', 'it': 'IT', 'de': 'DE', 'pt': 'PT'}
AZURE = 'https://api.cognitive.microsofttranslator.com/translate'
GOOGLE = 'https://translation.googleapis.com/language/translate/v2'
DEEPL_FREE = 'https://api-free.deepl.com/v2/translate'
MYMEMORY = 'https://api.mymemory.translated.net/get'
GOOGLE_WEB = 'https://translate.googleapis.com/translate_a/single'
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
    if provider in ('deepl', 'google', 'azure'):
        return bool(cfg.get('api_key'))
    if provider == 'libretranslate':
        return bool(cfg.get('endpoint'))
    if provider in ('mymemory', 'google_web'):
        return True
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


def _request_json_get(url, headers=None, timeout=20):
    request = urllib.request.Request(url, headers=headers or {})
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


def _azure(cfg, texts, source):
    key = str(cfg.get('api_key') or '')
    if not key:
        raise ValueError('Falta la clave del traductor online.')
    url = AZURE + '?api-version=3.0&from=' + urllib.parse.quote(source) + '&to=es'
    headers = {'Ocp-Apim-Subscription-Key': key}
    if cfg.get('region'):
        headers['Ocp-Apim-Subscription-Region'] = str(cfg['region'])
    value = _request_json(url, [{'Text': text} for text in texts], headers)
    if not isinstance(value, list) or len(value) != len(texts):
        raise ValueError('El traductor online devolvió una traducción incompleta.')
    output = []
    for row in value:
        translations = row.get('translations') if isinstance(row, dict) else None
        if not isinstance(translations, list) or not translations:
            raise ValueError('El traductor online devolvió una respuesta no válida.')
        text = translations[0].get('text') if isinstance(translations[0], dict) else None
        if not isinstance(text, str):
            raise ValueError('El traductor online devolvió una respuesta no válida.')
        output.append(text)
    return output


def _google(cfg, texts, source):
    key = str(cfg.get('api_key') or '')
    if not key:
        raise ValueError('Falta la clave del traductor online.')
    url = GOOGLE + '?key=' + urllib.parse.quote(key)
    value = _request_json(url, {'q': texts, 'source': source, 'target': 'es', 'format': 'text'}, {})
    rows = (value.get('data') or {}).get('translations') if isinstance(value, dict) else None
    if not isinstance(rows, list) or len(rows) != len(texts):
        raise ValueError('El traductor online devolvió una traducción incompleta.')
    return [str(row.get('translatedText') or '') for row in rows]


def _mymemory(cfg, texts, source):
    email = str(cfg.get('email') or '')
    output = []
    for text in texts:
        params = {'q': text, 'langpair': source + '|es'}
        if email:
            params['de'] = email
        url = MYMEMORY + '?' + urllib.parse.urlencode(params)
        value = _request_json_get(url)
        if not isinstance(value, dict):
            raise ValueError('El traductor online devolvió una respuesta no válida.')
        if value.get('quotaFinished'):
            raise RuntimeError('La cuota diaria del traductor online se ha agotado.')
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
        url = GOOGLE_WEB + '?' + urllib.parse.urlencode(params)
        value = _request_json_get(url)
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
    if provider == 'azure':
        call = _azure
    elif provider == 'google':
        call = _google
    elif provider == 'deepl':
        call = _deepl
    elif provider == 'libretranslate':
        call = _libretranslate
    elif provider == 'mymemory':
        call = _mymemory
    elif provider == 'google_web':
        call = _google_web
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
