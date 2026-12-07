import json,sys,subprocess,os,difflib,re
from pocketsphinx import Decoder
from concurrent.futures import ProcessPoolExecutor
L=json.load(open('tools/voice/lines.json'))
def norm(s): return re.sub(r'[^a-z ]',' ',s.lower()).split()
def one(l):
    f='assets/voice/%s.mp3'%l['key']
    if not os.path.exists(f): return None
    d=Decoder(samprate=16000)
    raw=subprocess.run(['ffmpeg','-v','quiet','-i',f,'-ac','1','-ar','16000','-f','s16le','-'],capture_output=True).stdout
    d.start_utt(); d.process_raw(raw,full_utt=True); d.end_utt()
    h=d.hyp().hypstr if d.hyp() else ''
    a,b=norm(l['text']),norm(h)
    r=difflib.SequenceMatcher(None,a,b).ratio()
    # first/last words check
    return {'key':l['key'],'text':l['text'],'hear':h,'r':round(r,2),'dur':len(raw)/32000}
with ProcessPoolExecutor(8) as ex:
    res=[x for x in ex.map(one,L) if x]
json.dump(res,open('/tmp/clip_check.json','w'),indent=1)
print(len(res))
