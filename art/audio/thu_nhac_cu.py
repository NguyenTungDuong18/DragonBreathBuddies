"""Kiểm tra nhạc cụ: đúng cao độ không, bồi âm ra sao."""
import time
from instruments import *

def report(name, y, f=None):
    m = y if y.ndim == 1 else y.mean(axis=1)
    seg = m[int(.15*SR):int(.15*SR)+32768]
    seg = np.pad(seg, (0, 32768-len(seg)))
    sp = np.abs(np.fft.rfft(seg*np.hanning(32768), 262144))
    fr = np.fft.rfftfreq(262144, 1/SR)
    k = np.argmax(sp); line = f"{name:10s} đỉnh {np.max(np.abs(m)):.2f} f={fr[k]:.1f}"
    if f:
        near = (fr>f*.94)&(fr<f*1.06); p = fr[near][np.argmax(sp[near])]
        line += f" lệch {1200*np.log2(p/f):+.0f} cent; bồi âm dB:" + " ".join(f"{20*np.log10(sp[(fr>f*h*.97)&(fr<f*h*1.03)].max()/sp[near].max()):.0f}" for h in range(2,8) if f*h<19000)
    print(line)
S=[2,4,7,9,11]
r=rng_of(1)
for nm in ("D5","A5","E6"):
    t=time.time(); report("sáo "+nm, flute([(0,3,note(nm),"")],.6,2,S), hz(note(nm)))
print(time.time()-t)
for nm in ("D3","A4","D6"): report("tranh "+nm, tranh(note(nm),r), hz(note(nm)))
for nm in ("G3","D5"): report("nguyệt "+nm, nguyet(note(nm),r), hz(note(nm)))
report("bass D2", bass(note("D2"),r), hz(note("D2")))
report("bầu A4", bau([(0,3,69,"")],.6,2,S), 440)
report("tù và D4", horn([(0,3,62,"")],.6,2,S), hz(62))
t=time.time(); report("dây D4", strings(62,2,r), hz(62)); print(time.time()-t)
report("trống", big_drum(r),58); report("cồng", gong(110,r),110); report("đá", dan_da(69,r),440)
for nm in ("A4", "E5"):
    report("nhị " + nm, nhi([(0, 3, note(nm), "")], .6, 2, S), hz(note(nm)))
report("cồng", cong(196, r), 196); report("tre", tre(r)); report("gõ gỗ", go(r))
