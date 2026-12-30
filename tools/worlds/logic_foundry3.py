"""Assemble Foundry III from ordinary stock. All execution takes place on Play."""
from kit import Map, Path, write
from foundry3_art import skin, lenses
from foundry3_display import badge
from foundry3_ram import ram
from foundry3_alu import alu
from foundry3_plant import press
from foundry3_cpu import receive, rom, start, foldback, branch, PROGRAM


def build(program=PROGRAM):
    m=Map('foundry3','The Logic Foundry V2.56',1856,1856,version=2)
    m.view=[0,0,1856,1856]
    m.about='V2.56   /   P runs the CPU. Set switches with Oil 16, radius 2. Clear AUTO to stop on the next return.'
    skin(m)
    ram(m,624,352)
    alu(m,768,800)
    press(m,992,1216,'oil')
    press(m,1376,1216,'brine')
    receive(m)
    rom(m,program)
    start(m)
    foldback(m)
    branch(m)
    badge(m)
    lenses(m)
    return m


if __name__=='__main__':
    print(write(build(),Path(__file__).resolve().parents[2]/'godot/data/exemplar_maps'))
