"""Rebuild the standalone original Lastiara model and all embedded materials."""
from pathlib import Path
from mesh import Model
from portrait import head
from mane import hair
from regalia import sword,crown
from rig import rig, tailor
from textiles import materials
from wardrobe import dress
from festival import ceremony, comb


def build(path, field=False, festival=False):
    m = Model(field,festival)
    rig(m)
    materials(m)
    ceremony(m) if festival else dress(m)
    head(m)
    hair(m)
    comb(m) if festival else crown(m)
    sword(m)
    if not festival:
        tailor(m)
    path.parent.mkdir(exist_ok=True, parents=True)
    m.write(path)


if __name__ == '__main__':
    folder = Path(__file__).resolve().parents[2] / 'art/3d'
    for festival in (False,True):
        name = 'lastiara_festival' if festival else 'lastiara'
        build(folder/(name+'.glb'), festival=festival)
        build(folder/(name+'_field.glb'), field=True, festival=festival)
