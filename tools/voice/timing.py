# Estimate word timings for a narrator clip from its audio + known text.
# Output matches the ElevenLabs words shape: {"key","duration","words":[{"text","start","end"}]}
# Method: find speech span and pauses (energy), then align pauses to word boundaries
# (preferring punctuation) with dynamic programming, and spread words by length inside each stretch.
import sys, json, subprocess, re, numpy as np
SR=16000
def pcm(path):
    raw=subprocess.run(['ffmpeg','-v','error','-i',path,'-ac','1','-ar',str(SR),'-f','s16le','-'],capture_output=True,check=True).stdout
    return np.frombuffer(raw,dtype=np.int16).astype(np.float32)/32768
def timing(path,text,key):
    a=pcm(path); dur=len(a)/SR
    hop=SR//100; n=len(a)//hop
    db=20*np.log10(np.sqrt(np.mean(a[:n*hop].reshape(n,hop)**2,axis=1)+1e-12))
    voiced=db>max(db.max()-38,-55)
    idx=np.where(voiced)[0]; words=text.split()
    if len(idx)==0 or not words: return {"key":key,"duration":round(dur,3),"words":[]}
    s0,s1=idx[0]*0.01,(idx[-1]+1)*0.01
    gaps=[]; run=None
    for i in range(idx[0],idx[-1]+1):
        if not voiced[i]: run=i if run is None else run
        elif run is not None:
            if i-run>=12: gaps.append((run*0.01,i*0.01))
            run=None
    W=len(words); w=[len(re.sub(r'[^\w]','',x))+1 for x in words]
    cw=np.concatenate([[0],np.cumsum(w)])
    punct=[bool(re.search(r'[.,!?;:…—-]["\')]*$',x)) for x in words]
    rate=((s1-s0)-sum(g1-g0 for g0,g1 in gaps))/cw[-1]
    G=len(gaps)
    # node (g,b): gap g matched to boundary after word b. start node (-1,-1) at s0, end node (G,W-1) at s1
    def seg(t0,t1,b0,b1,g0,g1):
        unused=sum(gaps[k][1]-gaps[k][0] for k in range(g0+1,g1))
        speech=(t1-t0)-unused
        return (speech-rate*(cw[b1+1]-cw[b0+1]))**2 + 10*unused**2
    INF=1e18; best={(-1,-1):(0.0,None)}
    nodes=[(g,b) for g in range(G) for b in range(W-1)]+[(G,W-1)]
    for (g,b) in nodes:
        t1=gaps[g][0] if g<G else s1
        bc=INF; arg=None
        for (pg,pb),(c,_) in best.items():
            if pg<g and pb<b:
                t0=s0 if pg<0 else gaps[pg][1]
                v=c+seg(t0,t1,pb,b,pg,g)+(0 if g==G or punct[b] else 1.0)
                if v<bc: bc,arg=v,(pg,pb)
        if arg is not None: best[(g,b)]=(bc,arg)
    path=[]; cur=(G,W-1)
    while cur is not None: path.append(cur); cur=best[cur][1]
    path=path[::-1]
    out=[]
    for (pg,pb),(g,b) in zip(path,path[1:]):
        t0=s0 if pg<0 else gaps[pg][1]; t1=gaps[g][0] if g<G else s1
        tot=cw[b+1]-cw[pb+1]; t=t0
        for i in range(pb+1,b+1):
            d=(t1-t0)*w[i]/tot
            out.append({"text":words[i],"start":round(float(t),3),"end":round(float(t+d),3)}); t+=d
    return {"key":key,"duration":round(dur,3),"words":out}
if __name__=='__main__':
    print(json.dumps(timing(sys.argv[1],sys.argv[2],sys.argv[3])))
