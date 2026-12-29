"""Duración de cada pista de la radio -> data/radio_len.json (el navegador no puede medirlas antes de bajarlas)"""
import glob, json, os, subprocess
P = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'); d = {}
for f in sorted(glob.glob(P + '/assets/audio/radio/*.ogg') + glob.glob(P + '/assets/shop/musica_*.ogg')):
    n = os.path.basename(f)[:-4]; d[('@' + n[7:]) if '/shop/' in f else n] = round(float(subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', f], capture_output=True, text=True).stdout), 2)
json.dump(d, open(P + '/data/radio_len.json', 'w'), indent=0, sort_keys=True); print(len(d), 'pistas', round(sum(d.values())), 's')
