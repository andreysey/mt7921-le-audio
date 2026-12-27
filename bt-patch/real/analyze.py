#!/usr/bin/env python3
"""Lists how long the chip took to confirm each disconnect. Usage: btmon -r FILE -t | analyze.py"""
import re,sys
p={};cur=None;slow=[];ms=[]
def s(t):h,m,x=t.split(':');return int(h)*3600+int(m)*60+float(x)
for l in sys.stdin:
    l=re.sub(r'\x1b\[[0-9;]*m','',l)
    if re.match(r'^[<>@=]',l):
        t=re.search(r'(\d\d:\d\d:\d\d\.\d+)',l);cur=(l[0],'DC' if 'Disconnect Complete' in l else 'D' if l[0]=='<' and 'Disconnect (' in l else 'R' if 'LE Remove' in l else '',s(t[1]) if t else 0,t[1] if t else '')
    elif cur and cur[1] and 'Handle:' in l:
        h=re.search(r'Handle: (\d+)',l)[1]
        if cur[1]=='D':p[h]=cur[2:]
        elif h in p:
            a=p.pop(h);d=round(1000*(cur[2]-a[0]));
            if h in('1024','1025'):ms.append(d)
            if d>150:print(a[1][:12],h,'confirmed after',d,'ms')
        cur=None
ms.sort();print('sound links closed:',len(ms),'median',ms[len(ms)//2] if ms else '-','ms, over 150 ms:',sum(x>150 for x in ms),'never confirmed:',{k:v[1] for k,v in p.items()})
