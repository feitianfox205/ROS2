"""Optional Python client for the standalone MiniRobot local API. No ROS dependency."""
from urllib.request import urlopen, Request
import json
class Robot:
    def __init__(self,port=8765): self.base=f'http://127.0.0.1:{port}'
    def _request(self,path,method='GET'):
        with urlopen(Request(self.base+path,method=method),timeout=2) as r: return r.read().decode()
    def set_velocity(self,v,w): self._request(f'/api/velocity?v={float(v)}&w={float(w)}','POST')
    def stop(self): self._request('/api/stop','POST')
    def reset(self,obstacles=True): self._request('/api/reset?scene='+('obstacles' if obstacles else 'clear'),'POST')
    def reset_scene(self,scene):
        if scene not in ('clear','obstacles','warehouse','indoor','custom'): raise ValueError('invalid scene')
        self._request('/api/reset?scene='+scene,'POST')
    def get_pose(self): return tuple(map(float,self._request('/api/pose').split()))
    def get_state(self): return json.loads(self._request('/api/state'))
    def front_distance(self): return float(self._request('/api/front'))
    def get_scan(self): return list(map(float,self._request('/api/scan').split()))
