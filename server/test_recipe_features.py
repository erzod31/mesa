from server.test_api import api, send, recipe


def test_pagination_retains_initial_cursor_and_captures_concurrent_edit(api):
    for eid in ['a','b','c']: assert send(api,eid=eid,oid=eid).status_code==200
    first=api.get('/v1/snapshot?limit=2').json()
    assert [e['id'] for e in first['entities']]==['a','b'] and first['next']=='b'
    assert send(api,eid='a',base=1,oid='a2',data=recipe('Editada')).status_code==200
    page=api.get('/v1/snapshot',params={'limit':2,'after':first['next'],'epoch':first['generation'],'start_cursor':first['cursor']}).json()
    assert page['cursor']==first['cursor'] and page['next'] is None
    assert [e['id'] for e in page['entities']]==['c']
    changes=api.get('/v1/changes',params={'epoch':first['generation'],'cursor':first['cursor']}).json()
    assert changes['entities'][0]['data']['title']=='Editada'
    assert len(api.get('/v1/export').json()['entities'])==3
    assert api.get('/v1/snapshot?limit=2&epoch=wrong').status_code==409
