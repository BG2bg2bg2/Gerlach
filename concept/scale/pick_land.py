"""Finds the horizon of the chosen landscape and stores it. usage: pick_land.py NUMBER MAN_NUMBER"""
import json, os, shutil, sys
import numpy as np
from PIL import Image
os.chdir(os.path.dirname(os.path.abspath(__file__))); k, m = sys.argv[1:3]
shutil.copy('cut/land_%s.png' % k, 'cut/land.png'); shutil.copy('cut/man_%s.png' % m, 'cut/man.png'); a = np.asarray(Image.open('cut/land.png').convert('RGB')).astype(float); h = a.shape[0]
row = np.median(a, 1); jump = np.abs(row[8:] - row[:-8]).sum(1); part = slice(int(h * .30), int(h * .55)); y = int(np.argmax(jump[part])) + part.start + 4
json.dump({'horizon': y}, open('cut/land.json', 'w')); print('horizon at row %d of %d (%.0f%%)' % (y, h, 100 * y / h), 'man', Image.open('cut/man.png').size)
