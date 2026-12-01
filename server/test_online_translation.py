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
        seen.append((request.full_url, request.get_header('Authorization')))
        body = json.loads(request.data.decode('utf-8'))
        seen.append(body)
        return Response()

    opener = type('Opener', (), {'open': staticmethod(open_)} )()
    monkeypatch.setattr(online_translation.urllib.request, 'build_opener', lambda *args: opener)


def test_deepl_online_translation_sends_texts_and_keeps_quantities(tmp_path, monkeypatch):
    _configure(monkeypatch, tmp_path, {'provider': 'deepl', 'api_key': 'test-key'})
    seen = []
    _fake_http(monkeypatch, {'translations': [{'text': 'Mezcla 2 huevos.'}]}, seen)
    assert online_translation.available() is True
    assert online_translation.translate_texts(['Mix 2 eggs.'], 'en') == ['Mezcla 2 huevos.']
    url, authorization = seen[0]
    assert url == 'https://api-free.deepl.com/v2/translate'
    assert authorization == 'DeepL-Auth-Key test-key'
    assert seen[1]['source_lang'] == 'EN' and seen[1]['target_lang'] == 'ES'


def test_online_translation_keeps_original_when_number_changes(tmp_path, monkeypatch):
    _configure(monkeypatch, tmp_path, {'provider': 'deepl', 'api_key': 'test-key'})
    seen = []
    _fake_http(monkeypatch, {'translations': [{'text': 'Mezcla 3 huevos.'}]}, seen)
    # The online output changed "2" to "3": the original must be preserved.
    assert online_translation.translate_texts(['Mix 2 eggs.'], 'en') == ['Mix 2 eggs.']


def test_online_translation_is_optional_without_config(tmp_path, monkeypatch):
    _configure(monkeypatch, tmp_path, {})
    assert online_translation.available() is False


def test_libretranslate_provider(tmp_path, monkeypatch):
    _configure(monkeypatch, tmp_path, {'provider': 'libretranslate', 'endpoint': 'https://translate.example'})
    seen = []
    _fake_http(monkeypatch, {'translatedText': 'Mezcla 2 huevos.'}, seen)
    assert online_translation.available() is True
    assert online_translation.translate_texts(['Mix 2 eggs.'], 'en') == ['Mezcla 2 huevos.']
    assert seen[0][0] == 'https://translate.example/translate'
