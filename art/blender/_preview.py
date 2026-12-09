# usage: python _preview.py <enemy_module> <outdir>
import sys, os, importlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bw_kit as K
m = importlib.import_module(sys.argv[1])
K.preview(m.NAME, m.build, sys.argv[2], m.CENTER, m.RADIUS, m.FLOOR)
