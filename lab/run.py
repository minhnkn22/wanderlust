"""Run from the project root with npm run lab -- --help."""
import argparse,os,subprocess
from pathlib import Path
from review import build
p=argparse.ArgumentParser()
p.add_argument('--profile',type=Path,default=Path('lab/sites/malibu.json'))
p.add_argument('--baseline',type=Path,default=Path('lab/baseline'))
p.add_argument('--out',type=Path,default=Path('dist/trial'))
p.add_argument('--page',type=Path,default=Path('dist/lab.html'))
p.add_argument('--report-only',action='store_true')
a=p.parse_args()
def run(*args):
    subprocess.run(args,check=True,env={**os.environ,'LAB_PROFILE':str(a.profile)})
run('node','lab/validate.mjs','check')
if not a.report_only:
    run('node','art/light-view.mjs',a.out)
    run('node','lab/stride.mjs',a.out/'motion')
    run('node','lab/stride.mjs',a.out/'motion/run','run')
build(a.profile,a.baseline,a.out,a.page)
