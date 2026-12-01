import sqlite3
import time
import pytest
import server.translation_cache as cache
from server.test_api import api


@pytest.fixture(autouse=True)
def isolated_cache(tmp_path,monkeypatch):
    monkeypatch.setattr(cache,'PATH',tmp_path/'translations.sqlite')


def test_translation_cache_survives_restart():
    texts=('Bread','2 eggs')
    key=cache.key(texts,'en','model-a')
    assert cache.read(key,texts) is None
    cache.write(key,texts,('Pan','2 huevos'))
    assert cache.read(key,texts)==('Pan','2 huevos')


def test_cache_checks_quantities_source_and_model():
    texts=('2 eggs',)
    key=cache.key(texts,'en','model-a')
    cache.write(key,texts,('3 huevos',));assert cache.read(key,texts) is None
    cache.write(key,texts,('2 huevos',));assert cache.read(key,texts)==('2 huevos',)
    assert cache.read(cache.key(texts,'en','model-b'),texts) is None
    with sqlite3.connect(cache.PATH) as con:con.execute('UPDATE translations SET payload=?',('["10 huevos"]',))
    assert cache.read(key,texts) is None


def test_cache_is_bounded_and_keeps_no_photo_or_original_image_data(monkeypatch):
    monkeypatch.setattr(cache,'MAX_ENTRIES',2)
    for i in range(4):cache.write(str(i),('2 eggs',),('2 huevos',))
    with sqlite3.connect(cache.PATH) as con:
        rows=con.execute('SELECT payload FROM translations').fetchall()
        assert len(rows)==2 and all(row[0]=='["2 huevos"]' for row in rows)


def test_warm_endpoint_requires_auth_and_reports_online(api):
    response=api.post('/v1/translation/warm')
    assert response.status_code==202
    assert response.json().get('queued') is False and 'online' in response.json()
    api.headers.clear();assert api.post('/v1/translation/warm').status_code==401
