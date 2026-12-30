# Prova a conta e o chat da tela do Mac neste PC, sem janela (Edge escondido) e contra o servidor de mentira. O programa do Mac (Lab404.swift) é provado por prova.py, no Mac.
import http.server,subprocess as sp,sys,os,threading,urllib.request,tempfile,json
A=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); L=os.path.dirname(A); fim=threading.Event(); res=[]
sv=sp.Popen([sys.executable,A+'/prova/falso.py','18656']); J=sp.run([sys.executable,A+'/jogos.py',L+'/tela/layout.xaml',tempfile.gettempdir()+'/jogos.json','jangada=Corewake.app'],capture_output=True)
PONTE='''let G=null,E={status:'Tudo atualizado',botao:'JOGAR',pode:true,ocupado:false,problema:false,progresso:0,versao:'v',aberto:false};window.ponteFalsa=async(n,d)=>{if(n==='pronta')return{temConta:true,passe:null,estado:E};if(n==='guarda'){G=d.passe;return}if(n==='jogar'){recebe({pode:false,botao:'JOGANDO',aberto:true});setTimeout(()=>recebe({pode:true,botao:'JOGAR',aberto:false}),2500);return}
if(n==='videos')return await(await fetch('/feed.xml')).text();if(n==='capa')return 'capa.jpg';if(n==='assiste')window.assistiu=d;
if(n==='vai'){if(!/^\\/(auth\\/v1|rest\\/v1\\/rpc)\\//.test(d.rel))throw Error('recusado');const r=await fetch('/sv'+d.rel,{method:'POST',body:d.corpo,headers:d.passe?{Authorization:'Bearer '+d.passe}:{}});return{http:r.status,corpo:await r.text()}}}'''
class H(http.server.BaseHTTPRequestHandler):
    def log_message(s,*a): pass
    def vai(s,c,b,t='text/html; charset=utf-8'): s.send_response(c); s.send_header('Content-Type',t); s.send_header('Content-Length',str(len(b))); s.end_headers(); s.wfile.write(b)
    def do_GET(s):
        n=s.path.split('?')[0].strip('/') or 'index.html'
        if n=='ponte.js': return s.vai(200,PONTE.encode(),'text/javascript')
        if n=='roda.js': return s.vai(200,("(async()=>{while(!window.telaPronta)await new Promise(r=>setTimeout(r,50));let r;try{r=await(async()=>{"+open(A+'/prova/conta.js',encoding='utf-8').read()+"\n})()}catch(e){r='ERRO '+e.stack}await fetch('/fim',{method:'POST',body:JSON.stringify([r,veTudo(),G])})})()").replace('const ve = []','const ve = window.VE = []').replace('veTudo()','window.VE').encode(),'text/javascript')
        for d in (A+'/tela',L+'/tela',tempfile.gettempdir(),A+'/prova'):
            f=os.path.join(d,os.path.basename(n))
            if os.path.isfile(f):
                b=open(f,'rb').read(); 
                if n=='index.html': b=b.replace(b'<script src="conta.js">',b'<script src="ponte.js"></script><script src="conta.js">').replace(b'</body>',b'<script src="roda.js"></script></body>')
                return s.vai(200,b,{'html':'text/html; charset=utf-8','js':'text/javascript','css':'text/css','json':'application/json'}.get(n.split('.')[-1],'image/png'))
        s.vai(404,b'')
    def do_POST(s):
        b=s.rfile.read(int(s.headers.get('Content-Length',0)))
        if s.path=='/fim': res.append(json.loads(b)); s.vai(200,b''); fim.set(); return
        q=urllib.request.Request('http://127.0.0.1:18656'+s.path[3:],b,{'apikey':'sb_publishable_prova','Authorization':s.headers.get('Authorization') or '','Content-Type':'application/json'})
        try: r=urllib.request.urlopen(q); s.vai(r.status,r.read(),'application/json')
        except urllib.error.HTTPError as e: s.vai(e.code,e.read(),'application/json')
h=http.server.ThreadingHTTPServer(('127.0.0.1',18771),H); threading.Thread(target=h.serve_forever,daemon=True).start(); perfil=tempfile.mkdtemp()
e=sp.Popen([r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe','--headless=new','--disable-gpu','--no-first-run','--user-data-dir='+perfil,'--window-size=1280,720','--remote-debugging-port=0','http://127.0.0.1:18771/'],stdout=sp.DEVNULL,stderr=sp.DEVNULL)
fim.wait(70); e.terminate(); sv.kill(); r=res[0] if res else ['não terminou',[],None]; print('\n'.join(r[1])); print('PROVA TELA:',r[0]); g=json.dumps(r[2] or {}); print('ok  ' if r[2] and 'segredo' not in g and r[2].get('nome')=='Bruna_2' else 'FALHA ','guarda só o passe e o nome')
