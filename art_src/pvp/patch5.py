import sys
sys.path.insert(0, r'C:\Users\Simfony\Desktop\ms\art_src\pvp')
from patch1_lib import apply
apply('base_economy.gd', [
    ('\tteam_factions = [mine_f, foe] if local_team == 0 else [foe, mine_f]\n', '\tteam_factions.assign([mine_f, foe] if local_team == 0 else [foe, mine_f])\n'),
])
apply('combat_sim.gd', [
    ('\tability_cd = [15.0, 15.0] if pvp_mode else [12.0, 45.0]\n', '\tability_cd.assign([15.0, 15.0] if pvp_mode else [12.0, 45.0])\n'),
])
print('ok')
