"""Dung Studio ma khong len truoc (Studio nam duoi van ve, chi trang khi thu nho). Can Pillow.
  duoi, chup chi nhan cua so xem-*.rbxlx de khong dung nham cua so cua Duong.
  python chupnen.py duoi <PID>            day xuong duoi cung, khong kich hoat (dang thu nho thi mo ra khong kich hoat)
  python chupnen.py mo <xem-doi.rbxlx>    mo Studio lang le, canh toi da 60 giay roi in PID (lo len truoc thi tra lai cua so cu)
  python chupnen.py mo                    mo Studio trang bat dau (de open_place mot game tren mang)
  python chupnen.py chup <PID> <file.png> chup dung cua so do (PrintWindow), khong lay tieu diem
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
def duoi(h):
    if u.IsIconic(h): u.ShowWindow(h,4)      # SW_SHOWNOACTIVATE
    u.SetWindowPos(h,1,0,0,0,0,0x13)         # HWND_BOTTOM, NOSIZE|NOMOVE|NOACTIVATE
def chup(h,path):
    if u.IsIconic(h): sys.exit('dang thu nho: chay "duoi" truoc')
    r=w.RECT(); u.GetWindowRect(h,ctypes.byref(r)); W,H=r.right-r.left,r.bottom-r.top
    dc=u.GetWindowDC(h); m=g.CreateCompatibleDC(dc); b=g.CreateCompatibleBitmap(dc,W,H); g.SelectObject(m,b)
    ok=u.PrintWindow(h,m,2)
    hd=(ctypes.c_uint32*10)(40,W,(-H)&0xffffffff,1|(32<<16)); buf=ctypes.create_string_buffer(W*H*4)
    g.GetDIBits(m,b,0,H,buf,hd,0); g.DeleteObject(b); g.DeleteDC(m); u.ReleaseDC(h,dc)
    Image.frombuffer('RGB',(W,H),buf,'raw','BGRX',0,1).save(path); print('ok' if ok else 'hong',W,H)
u.GetForegroundWindow.restype=w.HWND; u.SetForegroundWindow.argtypes=[w.HWND]
def pid_truoc():
    p=w.DWORD(); h=u.GetForegroundWindow(); u.GetWindowThreadProcessId(h,ctypes.byref(p)); return h,p.value
def tra(h,cu):
    # Studio vua gianh cua so truoc: thu nho no thi Windows tu tra tieu diem, roi mo lai o duoi cung
    u.ShowWindow(h,6); time.sleep(.03)
    if u.GetForegroundWindow()!=cu: u.SetForegroundWindow(cu)
    duoi(h)
def mo(path=None):
    path=path and os.path.abspath(path)
    if path and not (os.path.basename(path).startswith('xem-') and os.path.exists(path)): sys.exit('chi mo file xem-*.rbxlx')
    exe=max(glob.glob(r'C:\Program Files\Roblox\Versions\*\RobloxStudioBeta.exe'),key=os.path.getmtime)
    si=subprocess.STARTUPINFO(); si.dwFlags=1; si.wShowWindow=4
    cu,_=pid_truoc(); p=subprocess.Popen([exe,path] if path else [exe],startupinfo=si,creationflags=0x8|0x200,close_fds=True); lan=0; t=time.time(); xong=None
    while time.time()-t<60:
        h,q=pid_truoc()
        if q==p.pid:
            lan+=1; tra(h,cu)
        elif h: cu=h
        for x in tim(p.pid,True): u.SetWindowPos(x,1,0,0,0,0,0x13)
        b=ctypes.create_unicode_buffer(512)
        if xong is None:
            for x in tim(p.pid,True):
                u.GetWindowTextW(x,b,512)
                if ('.rbxlx' if path else 'Roblox Studio') in b.value: xong=time.time()
        elif time.time()-xong>12: break
        time.sleep(.01)
    print('PID',p.pid,'| so lan nhay len truoc da day xuong:',lan,'|','da mo' if xong else 'CHUA mo xong')
if __name__=='__main__':
    if sys.argv[1]=='mo': mo(*sys.argv[2:3]); sys.exit()
    h=tim(int(sys.argv[2])); duoi(h) if sys.argv[1]=='duoi' else chup(h,sys.argv[3])
