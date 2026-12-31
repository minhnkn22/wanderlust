"""Limit each independent build step and its own children to the approved job envelope."""
from pathlib import Path
import os,signal,subprocess,sys,time

def space(folder='.'):
    total=0
    with os.scandir(folder) as contents:
        for p in contents:
            try:
                if p.is_dir(follow_symlinks=False): total+=space(p.path)
                elif p.is_file(follow_symlinks=False): total+=p.stat(follow_symlinks=False).st_size
            except FileNotFoundError: pass
    return total

def rss(group):
    if sys.platform == "darwin":
        # BSD ps reports resident memory in KiB. Count only this child group.
        rows = subprocess.check_output(["ps", "-axo", "pgid=,rss="], text=True)
        return sum(int(size) * 1024 for pgid, size in
                   (row.split() for row in rows.splitlines()) if int(pgid) == group)
    total=0
    for name in os.listdir('/proc'):
        if not name.isdecimal():continue
        try:
            if os.getpgid(int(name))!=group:continue
            with open(f'/proc/{name}/statm') as info:
                total+=int(info.read().split()[1])*os.sysconf('SC_PAGE_SIZE')
        except (OSError, IndexError, ValueError):continue
    return total

def run(args):
    if space()>=1_350_000_000:raise RuntimeError("storage budget reached")
    print("BEGIN",*args,flush=True)
    started=time.monotonic(); last=started
    child=subprocess.Popen(args,start_new_session=True)
    peak=0
    try:
        while child.poll() is None:
            peak=max(peak,rss(child.pid))
            if peak>1_730_000_000:
                raise RuntimeError('RSS guard')
            if time.monotonic()-last>=3:
                if space()>1_370_000_000 or os.statvfs('.').f_bavail * os.statvfs('.').f_frsize < 3_300_000_000:raise RuntimeError('storage guard')
                last=time.monotonic()
            try:child.wait(timeout=.25)
            except subprocess.TimeoutExpired:pass
    finally:
        if child.poll() is None:
            os.killpg(child.pid,signal.SIGTERM)
            try:child.wait(timeout=5)
            except subprocess.TimeoutExpired:os.killpg(child.pid,signal.SIGKILL);child.wait()
        print("END",child.returncode,'peak_KiB',peak//1024,'elapsed',round(time.monotonic()-started,1),'space_MiB',space()>>20,flush=True)
    return child.returncode

if __name__=='__main__':sys.exit(run(sys.argv[1:]))
