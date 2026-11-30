from server.html_dom import DOM


def test_dom_parses_nested_tags_and_extracts_text():
    dom = DOM()
    dom.feed('<div class="card"><h1>Título</h1><p>Texto con <b>negrita</b>.</p></div>')
    nodes = list(dom.root.nodes())
    tags = [n.tag for n in nodes if n.tag]
    assert tags == ['div', 'h1', 'p', 'b']
    assert dom.root.text() == 'Título Texto con negrita .'
    card = next(n for n in nodes if n.tag == 'div')
    assert card.has('card') and not card.has('otra')


def test_dom_tolerates_unbalanced_and_stray_end_tags():
    dom = DOM()
    dom.feed('<div><p>Uno</p></div></span><p>Dos</p>')
    text = dom.root.text()
    assert 'Uno' in text and 'Dos' in text


def test_dom_excludes_script_and_style_content_from_text():
    dom = DOM()
    dom.feed('<div>Visible<script>alert(1)</script><style>body{}</style> Fin</div>')
    assert dom.root.text() == 'Visible Fin'


def test_dom_handles_self_closing_tags():
    dom = DOM()
    dom.feed('<div><img src="x.jpg"><br>Texto</div>')
    nodes = [n.tag for n in dom.root.nodes() if n.tag]
    assert nodes == ['div', 'img', 'br']
    assert dom.root.text() == 'Texto'
