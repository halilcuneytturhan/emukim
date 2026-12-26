"""Emukim sesleri: gerçek kayıtlar. python3 tool/ses/emukim.py <paketlerin klasörü> (numpy, scipy, ffmpeg, fluidsynth)"""
import sys
from lab import *
O=(sys.argv[2] if len(sys.argv)>2 else 'assets/sounds')+'/'
def ui(n,x,d,p,b):save(O+n+'.wav',fade(peak(pad(x,d),p),.001,b))
ui('flip',src('casino-audio/card-slide-3'),.26,.6,.08)
ui('tap',src('e:tap-fingertip'),.09,.5,.03)
ui('lock',lay((src('casino-audio/card-place-2'),0,.8),(src('e:lock-latch'),.03,.6)),.32,.6,.08)
# iki pizzicato nota, altında tahta tık
ui('correct',calgi([(0,45,67,100,.3),(.11,45,74,108,.5),(.11,12,74,80,.5)],.75),.75,.65,.3)
# dost meclisi: alkış + kontrbas, marimba, pizzicato kapanış
fin=calgi([(0,45,60,96,.2),(0,32,36,96,.3),(.13,45,64,98,.2),(.26,45,67,100,.2),(.39,45,72,112,.6),(.39,12,72,96,.8),(.39,12,76,90,.8),(.39,32,36,108,.8)],1.8)
ui('win',lay((fin,0,1),(fade(cut(src('opengameart/applause-1'),2,1.5),.25,.6),.3,.35)),1.8,.75,.6)
print(sorted(used))
