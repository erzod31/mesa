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


def test_online_translation_keeps_original_when_number_changes(tmp_path, monkeypatch):
    _configure(monkeypatch, tmp_path, {'provider': 'mymemory'})
    seen = []
    _fake_http(monkeypatch, {'responseData': {'translatedText': 'Mezcla 3 huevos.'}, 'responseStatus': 200}, seen)
    # The online output changed "2" to "3": the original must be preserved.
    assert online_translation.translate_texts(['Mix 2 eggs.'], 'en') == ['Mix 2 eggs.']


def test_online_translation_is_optional_without_config(tmp_path, monkeypatch):
    _configure(monkeypatch, tmp_path, {})
    assert online_translation.available() is False


def test_removed_key_providers_are_no_longer_configured(tmp_path, monkeypatch):
    for provider in ('deepl', 'google', 'azure', 'libretranslate'):
        _configure(monkeypatch, tmp_path, {'provider': provider, 'api_key': 'x', 'endpoint': 'https://x'})
        assert online_translation.available() is False
