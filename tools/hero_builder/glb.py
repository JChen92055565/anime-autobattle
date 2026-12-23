import json,struct,numpy as np
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}
NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
class GLB:
    def __init__(s,p):
        b=open(p,'rb').read(); n=struct.unpack('<I',b[12:16])[0]
        s.j=json.loads(b[20:20+n]); o=20+n; m=struct.unpack('<I',b[o:o+4])[0]; bin=b[o+8:o+8+m]
        s.views=[bin[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']] for v in s.j['bufferViews']]
    def get(s,i):
        a=s.j['accessors'][i];n=NC[a['type']];dt=CT[a['componentType']]
        if 'bufferView' in a:
            v=s.j['bufferViews'][a['bufferView']];st=v.get('byteStride');d=s.views[a['bufferView']];o=a.get('byteOffset',0)
            if st and st!=n*dt().itemsize:
                r=np.ndarray((a['count'],n),dt,d,o,(st,dt().itemsize)).copy()
            else: r=np.frombuffer(d,dt,a['count']*n,o).reshape(-1,n).copy()
        else: r=np.zeros((a['count'],n),dt)
        if 'sparse' in a:
            sp=a['sparse'];ix=np.frombuffer(s.views[sp['indices']['bufferView']],CT[sp['indices']['componentType']],sp['count'],sp['indices'].get('byteOffset',0))
            r[ix]=np.frombuffer(s.views[sp['values']['bufferView']],dt,sp['count']*n,sp['values'].get('byteOffset',0)).reshape(-1,n)
        return r
    def view(s,b,**k):
        s.views.append(bytes(b)); s.j['bufferViews'].append(dict(buffer=0,byteLength=len(b),**k)); return len(s.views)-1
    def add(s,arr,typ,target=None,mm=False,norm=False):
        arr=np.ascontiguousarray(arr); ct={v:k for k,v in CT.items()}[arr.dtype.type]
        v=s.view(arr.tobytes(),**({'target':target} if target else {}))
        a=dict(bufferView=v,componentType=ct,count=len(arr) if typ!='SCALAR' else arr.size,type=typ)
        if mm: a['min']=arr.reshape(len(arr),-1).min(0).tolist();a['max']=arr.reshape(len(arr),-1).max(0).tolist()
        if norm:a['normalized']=True
        s.j['accessors'].append(a);return len(s.j['accessors'])-1
    def save(s,p):
        # drop unused views
        used=set()
        def walk(o):
            if isinstance(o,dict):
                for k,v in o.items():
                    if k=='bufferView':used.add(v)
                    else:walk(v)
            elif isinstance(o,list):[walk(x) for x in o]
        walk({k:v for k,v in s.j.items() if k!='bufferViews'})
        mp={};nv=[];out=b''; parts=[];off=0
        for i in sorted(used):
            d=s.views[i];mp[i]=len(nv);v=dict(s.j['bufferViews'][i]);v['byteOffset']=off;v['byteLength']=len(d);nv.append(v)
            pad=(-len(d))%4;parts+= [d,b'\0'*pad];off+=len(d)+pad
        def re(o):
            if isinstance(o,dict):return {k:(mp[v] if k=='bufferView' else re(v)) for k,v in o.items()}
            if isinstance(o,list):return [re(x) for x in o]
            return o
        j=re({k:v for k,v in s.j.items() if k!='bufferViews'});j['bufferViews']=nv;j['buffers']=[{'byteLength':off}]
        J=json.dumps(j,separators=(',',':'),ensure_ascii=False,default=lambda o:o.item()).encode();J+=b' '*((-len(J))%4);B=b''.join(parts)
        open(p,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(J)+len(B))+struct.pack('<I4s',len(J),b'JSON')+J+struct.pack('<I4s',len(B),b'BIN\0')+B)
