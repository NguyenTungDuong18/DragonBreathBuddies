"""Mo Studio BINH THUONG (khong dung vao vi tri, tieu diem cua so nao), mo lan luot tung doi.
  python W7/studio.py mo <xem-doi.rbxlx>     in PID
  python W7/studio.py chup <PID> <file.png>  chi doc hinh cua so do
  python W7/studio.py dong <PID>             dong dung cua so xem-*.rbxlx
"""
import ctypes,sys,subprocess,time,glob,os
from ctypes import wintypes as w
from PIL import Image
u=ctypes.WinDLL('user32'); g=ctypes.WinDLL('gdi32')
u.SetProcessDPIAware()
for f,r,a in [(u.GetWindowDC,w.HDC,[w.HWND]),(g.CreateCompatibleDC,w.HDC,[w.HDC]),(g.CreateCompatibleBitmap,w.HBITMAP,[w.HDC,ctypes.c_int,ctypes.c_int]),(g.SelectObject,w.HGDIOBJ,[w.HDC,w.HGDIOBJ]),(u.PrintWindow,w.BOOL,[w.HWND,w.HDC,w.UINT]),(g.GetDIBits,ctypes.c_int,[w.HDC,w.HBITMAP,w.UINT,w.UINT,ctypes.c_void_p,ctypes.c_void_p,w.UINT]),(u.ReleaseDC,ctypes.c_int,[w.HWND,w.HDC]),(g.DeleteObject,w.BOOL,[w.HGDIOBJ]),(g.DeleteDC,w.BOOL,[w.HDC]),(u.SetWindowPos,w.BOOL,[w.HWND,w.HWND]+[ctypes.c_int]*4+[w.UINT]),(u.ShowWindow,w.BOOL,[w.HWND,ctypes.c_int])]:
    f.restype=r; f.argtypes=a
def tim(pid,ca_luc_dang_mo=False):
    out=[]
    @ctypes.WINFUNCTYPE(w.BOOL,w.HWND,w.LPARAM)
    def cb(h,_):
        p=w.DWORD(); u.GetWindowThreadProcessId(h,ctypes.byref(p))
        if p.value==pid and u.IsWindowVisible(h):
            b=ctypes.create_unicode_buffer(512); u.GetWindowTextW(h,b,512)
            if ca_luc_dang_mo or ('xem-' in b.value and '.rbxlx' in b.value): out.append(h)
        return True
    u.EnumWindows(cb,0)
    if ca_luc_dang_mo: return out
    if not out: sys.exit('khong thay cua so xem-*.rbxlx cua PID nay')
    return out[0]
def chup(h,path):
    if u.IsIconic(h): sys.exit('dang thu nho: chay "duoi" truoc')
    r=w.RECT(); u.GetWindowRect(h,ctypes.byref(r)); W,H=r.right-r.left,r.bottom-r.top
    dc=u.GetWindowDC(h); m=g.CreateCompatibleDC(dc); b=g.CreateCompatibleBitmap(dc,W,H); g.SelectObject(m,b)
    ok=u.PrintWindow(h,m,2)
    hd=(ctypes.c_uint32*10)(40,W,(-H)&0xffffffff,1|(32<<16)); buf=ctypes.create_string_buffer(W*H*4)
    g.GetDIBits(m,b,0,H,buf,hd,0); g.DeleteObject(b); g.DeleteDC(m); u.ReleaseDC(h,dc)
    Image.frombuffer('RGB',(W,H),buf,'raw','BGRX',0,1).save(path); print('ok' if ok else 'hong',W,H)

W7=os.path.dirname(os.path.abspath(__file__)); OK=W7+'/STUDIO-OK'; KHOA=W7+'/khoa-mo'; LOG=os.path.expandvars(r'%LOCALAPPDATA%\Roblox\logs')
def ps(c): return subprocess.run(['powershell','-NoProfile','-Command',c],capture_output=True,text=True).stdout.strip()
def mo(path):
    path=os.path.abspath(path)
    if not (os.path.basename(path).startswith('xem-') and os.path.exists(path)): sys.exit('chi mo file xem-*.rbxlx')
    if not os.path.exists(OK): sys.exit('chua co STUDIO-OK: Studio chua dang nhap, lam viec khac')
    n,ram=ps('(Get-Process RobloxStudioBeta -EA SilentlyContinue).Count; [int]((Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory/1MB)').split()[:2] if ps('(Get-Process RobloxStudioBeta -EA SilentlyContinue).Count') else ('0','99')
    if int(n)>=6 or int(ram)<5: sys.exit(f'dang co {n} Studio, RAM trong {ram} GB: doi roi thu lai')
    t=time.time()
    while True:
        try: os.mkdir(KHOA); break
        except FileExistsError:
            if time.time()-os.path.getmtime(KHOA)>150: os.rmdir(KHOA); continue
            if time.time()-t>100: sys.exit('doi khoa qua lau, thu lai sau')
            time.sleep(2)
    try:
        exe=max(glob.glob(r'C:\Program Files\Roblox\Versions\*\RobloxStudioBeta.exe'),key=os.path.getmtime)
        t0=time.time(); p=subprocess.Popen([exe,path],creationflags=0x8|0x200,close_fds=True); hong=False; xong=False
        while time.time()-t0<70:
            for f in glob.glob(LOG+'/*_Studio_*_last.log'):
                if os.path.getctime(f)>=t0-1 and 'show login dialog' in open(f,encoding='utf8',errors='ignore').read(): hong=True
            if hong: break
            b=ctypes.create_unicode_buffer(512)
            for h in tim(p.pid,True):
                u.GetWindowTextW(h,b,512)
                if 'xem-' in b.value: xong=True
            if xong: break
            time.sleep(1)
        if hong:
            p.kill()
            if os.path.exists(OK): os.remove(OK)
            sys.exit('Studio lai dang xuat: da dong cua so va go STUDIO-OK, bao main')
        time.sleep(10); print('PID',p.pid,'da mo' if xong else 'CHUA vao han')
    finally:
        if os.path.isdir(KHOA): os.rmdir(KHOA)
if __name__=='__main__':
    a=sys.argv
    if a[1]=='mo': mo(a[2])
    elif a[1]=='chup': chup(tim(int(a[2])),a[3])
    elif a[1]=='dong': tim(int(a[2])); os.kill(int(a[2]),9); print('da dong')
