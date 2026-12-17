"""Rebuild the CC0 cladding maps from checked Poly Haven 1k sources."""
from pathlib import Path
import subprocess,hashlib,tempfile
SOURCES={
  "brushed_concrete_arm_1k.jpg":"374e4408acfb0bb4512f904f6fd3ae1006195ed12f2e258625b5b8b3a91f6528",
  "brushed_concrete_diff_1k.jpg":"4054ed6eb65cd063356ffb4a88706b7d7b78c5435051c48bf0ee64290f04bc8c",
  "brushed_concrete_nor_gl_1k.jpg":"f4953a881f34627cefcc22f780d392314635e31bb41f75cf3888a5af55c21820",
  "coral_stone_wall_arm_1k.jpg":"600fe41279a31d35440456602fecf5ae5cad095b820846b8d6034523d552bd72",
  "coral_stone_wall_diff_1k.jpg":"45e4bcbb4ac9b03d34896f5d9f9be26dd0b5ec9f161484f6284b949dc25f9f31",
  "coral_stone_wall_nor_gl_1k.jpg":"300d9860306a5acb521cc2034ede5dc70cf26886b05f6a7d5a41f0a2d412f05c",
  "japanese_cedar_planks_arm_1k.jpg":"b58d152975965c71dfc9b219c6a80b4d2718b7d6c144682d794dd6a11061cfb4",
  "japanese_cedar_planks_diff_1k.jpg":"cce8e8c5e5e6ba7956a6edf9fa6121c57fa2bfab0ebd672951bede9e053cbec4",
  "japanese_cedar_planks_nor_gl_1k.jpg":"2537ec9d8589caf8a89ef4e733d015318030d9ee9e2c2fdfa1471154770ebbea",
  "stacked_stone_wall_arm_1k.jpg":"971eef302ddca36381a4a365582e07eab13929bc37b32b49790cbcc7d93f31c7",
  "stacked_stone_wall_diff_1k.jpg":"91217c3edf4f288eb8fa31ef208d8f6067d75320a8a66b32cd6f3965b763c45a",
  "stacked_stone_wall_nor_gl_1k.jpg":"5115f1f61a790a582f7e5713e84f1752591bf2d26229557b418c3afcd99406c3",
}
def build(cache):
    out=Path('src/assets')
    for f,sha in SOURCES.items():
        name,part=f.split('_nor_gl_') if '_nor_gl_' in f else f.rsplit('_',2)[0:2]
        target=cache/f
        url=f'https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/{name}/{f}'
        if not target.exists():
            subprocess.run(['curl','-fsSL','--retry','2','-A','Coastline texture preparation',url,'-o',target],check=True)
        if hashlib.sha256(target.read_bytes()).hexdigest()!=sha: raise ValueError(f)
        w='512' if part=='arm' or name.startswith(('brushed','japanese')) else '1024'
        subprocess.run(['convert',target,'-resize',w+'x'+w,'-quality','89',out/(f[:-7]+'.webp')],check=True)
if __name__=='__main__':
    import sys
    with tempfile.TemporaryDirectory() as tmp:
        build(Path(sys.argv[1] if len(sys.argv)>1 else tmp))
