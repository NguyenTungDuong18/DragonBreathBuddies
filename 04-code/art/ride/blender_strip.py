"""Chạy render_ride.py trong Blender ngầm: blender -b --python art/ride/blender_strip.py -- strip Youth|Adult [test] [chỉ số ảnh]
Biến môi trường RIDE_OUT = tệp ảnh ra; PYLIB = thư mục chứa Pillow cho Python của Blender."""
import os, sys, runpy
HERE = os.path.dirname(os.path.abspath(__file__))
if os.environ.get('PYLIB'): sys.path.insert(0, os.environ['PYLIB'])
sys.argv = ['render_ride.py'] + sys.argv[sys.argv.index('--') + 1:]
runpy.run_path(os.path.join(HERE, 'render_ride.py'), run_name='__main__')
