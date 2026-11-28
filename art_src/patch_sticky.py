p = r'C:\Users\Simfony\Desktop\ms\scripts\combat_sim.gd'
s = open(p, encoding='utf-8', newline='').read()
crlf = '\r\n' in s
s = s.replace('\r\n','\n')
pairs = [
 ('_scan(u.pos, u.team, maxf(float(DATA[u.kind].range) + 4.8, 12.5)) if u.kind != "engineer" else {}', '_scan(u.pos, u.team, maxf(float(DATA[u.kind].range) + 4.8, 12.5), Rect2i(), str(u.target_type), int(u.target_id)) if u.kind != "engineer" else {}'),
 ('var found := _scan(u.pos,u.team,maxf(float(DATA[u.kind].range)+3.5,11.8))\n', 'var found := _scan(u.pos,u.team,maxf(float(DATA[u.kind].range)+3.5,11.8),Rect2i(),str(u.target_type),int(u.target_id))\n'),
]
for o,n in pairs:
    assert o in s, o
    s = s.replace(o,n,1)
if crlf: s = s.replace('\n','\r\n')
open(p,'w',encoding='utf-8',newline='').write(s)
print('ok')
