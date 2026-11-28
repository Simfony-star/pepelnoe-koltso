import re

D = r'C:\Users\Simfony\Desktop\ms\scripts' + '\\'


def load(p):
    s = open(p, encoding='utf-8', newline='').read()
    return s.replace('\r\n', '\n'), ('\r\n' in s)


def save(p, s, crlf):
    if crlf:
        s = s.replace('\r\n', '\n').replace('\n', '\r\n')
    open(p, 'w', encoding='utf-8', newline='').write(s)


def apply(name, edits, post=None):
    s, c = load(D + name)
    for e in edits:
        o, n = e[0], e[1]
        cnt = e[2] if len(e) > 2 else 1
        assert o in s, (name, o[:90])
        s = s.replace(o, n) if cnt == 0 else s.replace(o, n, cnt)
    if post:
        s = post(s)
    save(D + name, s, c)