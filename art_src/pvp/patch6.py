import sys
sys.path.insert(0, r'C:\Users\Simfony\Desktop\ms\art_src\pvp')
from patch1_lib import apply
apply('main.gd', [
    ('\tvar tm := 1\n\tvar ids: Array = c.get("ids", [])\n', '\tvar tm := 1\n\tvar ids: Array = []\n\tfor raw_id: Variant in (c.get("ids", []) as Array):\n\t\tids.append(int(raw_id))\n'),
])
print('ok')
