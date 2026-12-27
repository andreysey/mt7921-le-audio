import array,sys,wave,math
w=wave.open(sys.argv[1]);n=w.getnframes();r=w.getframerate();c=w.getnchannels()
a=array.array('h',w.readframes(n))[::c];k=r//2
v=[math.sqrt(sum(x*x for x in a[i:i+k])/k) for i in range(0,len(a)-k+1,k)]
db=lambda x:20*math.log10(max(x,.5)/32768)
z=sum(1 for x in v if x<1)
print(f"  length {len(a)/r:.0f} s, loudest {db(max(v or [0])):.0f} dB, quietest {db(min(v or [0])):.0f} dB, completely silent: {z/2:.0f} s")
print("  Microphone:", "NO SOUND arrived" if not v or max(v)<30 else "sound arrived")
