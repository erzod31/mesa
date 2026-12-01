import json

import pytest

from server import online_translation


def _configure(monkeypatch, tmp_path, value):
    cfg = tmp_path / 'online-translation.json'
    cfg.write_text(json.dumps(value), encoding='utf-8')
    monkeypatch.setattr(online_translation, 'CONFIG', cfg)


def _fake_http(monkeypatch, payload, seen):
    class Response:
        def __enter__(self):
            return self

        def __exit__(self, *args):
            return False

        def read(self, _size):
            return json.dumps(payload).encode('utf-8')

    def open_(request, timeout=None):
        seen.append((request.full_url, dict(request.headers)))
        if request.data is not None:
            seen.append(json.loads(request.data.decode('utf-8')))
        return Response()

    opener = type('Opener', (), {'open': staticmethod(open_)} )()
    monkeypatch.setattr(online_translation.urllib.request, 'build_opener', lambda *args: opener)


def test_deepl_online_translation_sends_texts_and_keeps_quantities(tmp_path, monkeypatch):
    _configure(monkeypatch, tmp_path, {'provider': 'deepl', 'api_key': 'test-key'})
    seen = []
    _fake_http(monkeypatch, {'translations': [{'text': 'Mezcla 2 huevos.'}]}, seen)
    assert online_translation.available() is True
    assert online_translation.translate_texts(['Mix 2 eggs.'], 'en') == ['Mezcla 2 huevos.']
    url, headers = seen[0]
    assert url == 'https://api-free.deepl.com/v2/translate'
    assert headers.get('Authorization') == 'DeepL-Auth-Key test-key'
    assert seen[1]['source_lang'] == 'EN' and seen[1]['target_lang'] == 'ES'


def test_google_provider(tmp_path, monkeypatch):
    _configure(monkeypatch, tmp_path, {'provider': 'google', 'api_key': 'g-key'})
    seen = []
    _fake_http(monkeypatch, {'data': {'translations': [{'translatedText': 'Mezcla 2 huevos.'}]}}, seen)
    assert online_translation.available() is True
    assert online_translation.translate_texts(['Mix 2 eggs.'], 'en') == ['Mezcla 2 huevos.']
    assert seen[0][0] == 'https://translation.googleapis.com/language/translate/v2?key=g-key'
    assert seen[1] == {'q': ['Mix 2 eggs.'], 'source': 'en', 'target': 'es', 'format': 'text'}


def test_azure_provider(tmp_path, monkeypatch):
    _configure(monkeypatch, tmp_path, {'provider': 'azure', 'api_key': 'az-key', 'region': 'westeurope'})
    seen = []
    _fake_http(monkeypatch, [{'translations': [{'text': 'Mezcla 2 huevos.'}]}], seen)
    assert online_translation.available() is True
    assert online_translation.translate_texts(['Mix 2 eggs.'], 'en') == ['Mezcla 2 huevos.']
    url, headers = seen[0]
    assert url == 'https://api.cognitive.microsofttranslator.com/translate?api-version=3.0&from=en&to=es'
    assert headers.get('Ocp-apim-subscription-key') == 'az-key'
    assert headers.get('Ocp-apim-subscription-region') == 'westeurope'
    assert seen[1] == [{'Text': 'Mix 2 eggs.'}]


def test_online_translation_keeps_original_when_number_changes(tmp_path, monkeypatch):
    _configure(monkeypatch, tmp_path, {'provider': 'deepl', 'api_key': 'test-key'})
    seen = []
    _fake_http(monkeypatch, {'translations': [{'text': 'Mezcla 3 huevos.'}]}, seen)
    # The online output changed "2" to "3": the original must be preserved.
    assert online_translation.translate_texts(['Mix 2 eggs.'], 'en') == ['Mix 2 eggs.']


def test_online_translation_is_optional_without_config(tmp_path, monkeypatch):
    _configure(monkeypatch, tmp_path, {})
    assert online_translation.available() is False


def test_mymemory_provider_without_account(tmp_path, monkeypatch):
    _configure(monkeypatch, tmp_path, {'provider': 'mymemory'})
    seen = []
    _fake_http(monkeypatch, {'responseData': {'translatedText': 'Mezcla 2 huevos.'}, 'responseStatus': 200}, seen)
    assert online_translation.available() is True
    assert online_translation.translate_texts(['Mix 2 eggs.'], 'en') == ['Mezcla 2 huevos.']
    url, _headers = seen[0]
    assert url.startswith('https://api.mymemory.translated.net/get?')
    assert 'q=Mix+2+eggs.' in url and 'langpair=en%7Ces' in url


def test_google_web_provider_without_account(tmp_path, monkeypatch):
    _configure(monkeypatch, tmp_path, {'provider': 'google_web'})
    seen = []
    _fake_http(monkeypatch, [[['Mezcla 2 huevos.', 'Mix 2 eggs.', None, None]], None, 'en'], seen)
    assert online_translation.available() is True
    assert online_translation.translate_texts(['Mix 2 eggs.'], 'en') == ['Mezcla 2 huevos.']
    assert seen[0][0].startswith('https://translate.googleapis.com/translate_a/single?')


def test_libretranslate_provider(tmp_path, monkeypatch):
    _configure(monkeypatch, tmp_path, {'provider': 'libretranslate', 'endpoint': 'https://translate.example'})
    seen = []
    _fake_http(monkeypatch, {'translatedText': 'Mezcla 2 huevos.'}, seen)
    assert online_translation.available() is True
    assert online_translation.translate_texts(['Mix 2 eggs.'], 'en') == ['Mezcla 2 huevos.']
    assert seen[0][0] == 'https://translate.example/translate'
