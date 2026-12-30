# Prova o launcher de Mac inteiro, NO MAC do GitHub, com servidor local e uma chave só desta prova. Nada daqui usa a chave de verdade. Uso: prova.py <pasta de saída>
import subprocess as sp,os,sys,shutil,gzip,hashlib,base64,time,threading,http.server,functools,re,plistlib,signal
A=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); S=os.path.abspath(sys.argv[1]); T=os.path.join(S,'t'); os.makedirs(T); bons=ruins=0
def ve(n,ok,x=''):
    global bons,ruins; bons+=bool(ok); ruins+=not ok; print(('ok    ' if ok else 'FALHA ')+n+('' if ok else '  <<< '+str(x)[-600:]),flush=True)
r=lambda *a,**k: sp.run(a,capture_output=True,text=True,timeout=k.pop('t',90),**k)
K=T+'/k.pem'; r('openssl','genrsa','-out',K,'3072'); der=sp.run(['openssl','rsa','-in',K,'-RSAPublicKey_out','-outform','DER'],capture_output=True).stdout; assert len(der)>300,len(der)
open(T+'/Chave.swift','w').write('let CHAVE = "'+base64.b64encode(der).decode()+'"\n')
ps=[sp.Popen([A+'/monta.sh',T+'/'+n,T+'/Chave.swift',v],stdout=sp.PIPE,stderr=sp.STDOUT,text=True) for n,v in (('v1','1'),('v2','2'))]
for p in ps: o=p.communicate()[0]; print(o,flush=True); assert p.returncode==0
J=T+'/build/Corewake.app/Contents/MacOS'; os.makedirs(J); r('swiftc','-O',A+'/prova/Jogo.swift','-o',J+'/Corewake'); plistlib.dump(dict(CFBundleExecutable='Corewake',CFBundleIdentifier='invalid.prova.jogo',CFBundleName='Corewake',CFBundlePackageType='APPL'),open(T+'/build/Corewake.app/Contents/Info.plist','wb')); open(T+'/build/leva.txt','w').write('um\n'); r('codesign','--force','--sign','-',T+'/build/Corewake.app')
P1=18655; sv=sp.Popen([sys.executable,A+'/prova/falso.py',str(P1)])
def publica(d,v,prog,tela,jogo,cab='lab404-mac 1',mais=(),estraga=None,grande=False):
    q=d+'/arquivos'; os.makedirs(q,exist_ok=True); l={}
    def poe(o,rel): b=open(o,'rb').read(); h=hashlib.sha256(b).hexdigest(); l[rel]=f'{h} {len(b)}'; open(f'{q}/{h}.gz','wb').write(gzip.compress((b'maior que devia' if grande else bytes(c^1 for c in b)) if rel==estraga else b,mtime=0))
    for o,rel in ((prog,'Lab404.app'),(tela,'tela'),(jogo,'jogos/jangada')):
        for a,_,fs in os.walk(o):
            for f in fs: c=os.path.join(a,f); poe(c,rel+c[len(o):])
    for o,rel in mais: poe(o,rel)
    m=(cab+f'\nversao {v}\ndata 2026-12-28\n'+''.join(f'{b} {a}\n' for a,b in sorted(l.items()))).encode(); open(T+'/m','wb').write(m); s=sp.run(['openssl','dgst','-sha256','-sign',K,T+'/m'],capture_output=True).stdout; open(d+'/versao_mac.txt','wb').write(base64.b64encode(s)+b'\n'+m)
class H(http.server.SimpleHTTPRequestHandler):
    def log_message(s,*a): pass
    def do_GET(s):
        if s.path.startswith('/desvia/'): s.send_response(302); s.send_header('Location',s.path[7:]); s.end_headers(); return
        super().do_GET()
W=T+'/sv'; os.makedirs(W); h=http.server.ThreadingHTTPServer(('127.0.0.1',18770),functools.partial(H,directory=W)); threading.Thread(target=h.serve_forever,daemon=True).start(); U='http://127.0.0.1:18770/'
def copia(o,d): sp.run(['ditto',o,d],check=True)
tela1,tela2=T+'/tela1',T+'/tela2'
for t in (tela1,tela2): shutil.copytree(A+'/tela',t); open(t+'/conta.txt','w').write(f'http://127.0.0.1:{P1}\nsb_publishable_prova\n')
open(tela1+'/velha.png','w').write('some na 2'); open(tela2+'/index.html','a').write('<!-- 2 -->')
ap=T+'/apps/Lab 404.app'; R=T+'/raiz'; copia(T+'/v1/Lab 404.app',ap); X=lambda a:a+'/Contents/MacOS/Lab404'; LOG=lambda R=R: open(R+'/launcher.log').read() if os.path.exists(R+'/launcher.log') else ''
def so(sub,R=R,ap=ap,t=60): return r(X(ap),'-raiz',R,'-fonte',sub if '://' in sub else U+sub,'-so-atualiza',t=t).returncode
sha=lambda f: hashlib.sha256(open(f,'rb').read()).hexdigest()
iguais=lambda a,b: all(os.path.exists(b+c[len(a):]) and sha(c)==sha(b+c[len(a):]) for c in (os.path.join(d,f) for d,_,fs in os.walk(a) for f in fs))
publica(W+'/a',1,T+'/v1/Lab 404.app',tela1,T+'/build')
c=so('a'); g=R+'/jogos/jangada'; ve('instala do zero',c==0,LOG()); ve('jogo inteiro e igual',iguais(T+'/build',g)); ve('jogo pode ser aberto e a assinatura vale',os.access(g+'/Corewake.app/Contents/MacOS/Corewake',os.X_OK) and r('codesign','--verify','--strict',g+'/Corewake.app').returncode==0); ve('sobrou nada no cache',os.listdir(R+'/cache')==[],os.listdir(R+'/cache')); ve('segunda conferida não baixa nada',so('a')==0 and '0 do launcher, 0 do jogo' in LOG().splitlines()[-1],LOG())
os.chmod(g+'/Corewake.app/Contents/MacOS/Corewake',0o644); open(g+'/leva.txt','w').write('ha'); so('a'); ve('conserta arquivo estragado e permissão perdida',iguais(T+'/build',g) and os.access(g+'/Corewake.app/Contents/MacOS/Corewake',os.X_OK),LOG())
# versão 2: launcher novo, tela nova e jogo novo, tudo sozinho
shutil.copytree(T+'/build',T+'/build2'); open(T+'/build2/leva.txt','w').write('dois\n'); publica(W+'/b',2,T+'/v2/Lab 404.app',tela2,T+'/build2'); so('b')
for i in range(40):
    if 'versão 2: 0 do launcher' in LOG() and re.search(r'versao 2\n',open(R+'/instalado.txt').read()): break
    time.sleep(1)
time.sleep(1); ve('o próprio launcher virou o novo',plistlib.load(open(ap+'/Contents/Info.plist','rb'))['CFBundleVersion']=='2' and iguais(T+'/v2/Lab 404.app',ap),LOG()); ve('assinatura do launcher trocado vale',r('codesign','--verify','--strict','--all-architectures',ap).returncode==0); ve('reabriu e terminou a atualização',open(g+'/leva.txt').read()=='dois\n' and 'versao 2\n' in open(R+'/instalado.txt').read(),LOG()); ve('tirou o que saiu da versão',not os.path.exists(R+'/tela/velha.png')); ve('não ficou reabrindo',LOG().count('reabrindo')==1,LOG())
def recusa(n,sub,texto): a=sha(R+'/instalado.txt'); k=len(LOG()); c=so(sub); l=LOG()[k:]; ve('recusa '+n,c==1 and texto in l and sha(R+'/instalado.txt')==a and iguais(T+'/build2',g) and so('b')==0,l)
recusa('versão mais velha','a','mais velha')
def muda(n,f): shutil.copytree(W+'/b',W+'/'+n); f(W+'/'+n+'/versao_mac.txt')
def troca(f): b=open(f,'rb').read().replace(b'versao 2',b'versao 9'); open(f,'wb').write(b)
muda('falsa',troca); recusa('lista mexida depois de assinada','falsa','assinatura não confere')
def outra(f): r('openssl','genrsa','-out',T+'/o.pem','3072'); m=open(f,'rb').read().split(b'\n',1)[1]; open(T+'/m2','wb').write(m); open(f,'wb').write(base64.b64encode(sp.run(['openssl','dgst','-sha256','-sign',T+'/o.pem',T+'/m2'],capture_output=True).stdout)+b'\n'+m)
muda('outra',outra); recusa('assinada por outra chave','outra','assinatura não confere')
publica(W+'/win',9,T+'/v2/Lab 404.app',tela2,T+'/build2',cab='launcher 1'); recusa('lista da versão de Windows','win','desconhecida')
for k,rel in enumerate(('tela/../../fora.txt','/tmp/fora.txt','outra/x.txt','jogos/./x','tela\\x')): publica(W+f'/c{k}',9,T+'/v2/Lab 404.app',tela2,T+'/build2',mais=[(T+'/build/leva.txt',rel)]); recusa('caminho '+rel,f'c{k}','caminho recusado')
shutil.copytree(T+'/build2',T+'/build3'); open(T+'/build3/leva.txt','w').write('tres\n'); publica(W+'/e',9,T+'/v2/Lab 404.app',tela2,T+'/build3',estraga='jogos/jangada/leva.txt'); recusa('arquivo trocado do mesmo tamanho','e','estragado'); publica(W+'/g',9,T+'/v2/Lab 404.app',tela2,T+'/build3',estraga='jogos/jangada/leva.txt',grande=True); recusa('arquivo maior que o da lista','g','maior que o esperado')
recusa('redirecionamento','desvia/b','respondeu 302'); recusa('fonte sem https','http://exemplo.invalid','precisa ser https'); recusa('sem internet','https://exemplo.invalid','FALHOU')
# launcher novo com assinatura quebrada: não troca
qb=T+'/quebrado/Lab 404.app'; copia(T+'/v2/Lab 404.app',qb); open(qb+'/Contents/Resources/tela/estilo.css','a').write('/*x*/'); publica(W+'/q',9,qb,tela2,T+'/build2'); recusa('launcher com assinatura quebrada','q','conferência da Apple'); ve('e o launcher continua inteiro',iguais(T+'/v2/Lab 404.app',ap))
# tela de verdade, com conta, amigos, chat e jogo
env=dict(os.environ); shutil.copy(A+'/prova/conta.js',T+'/conta.js'); shutil.copy(A+'/prova/volta.js',T+'/volta.js'); k=len(LOG()); p=sp.Popen([X(ap),'-raiz',R,'-fonte',U+'b','-prova',T+'/conta.js','-jogo','-oi 1']); time.sleep(3); dois=sp.Popen([X(ap),'-raiz',R,'-fonte',U+'b'])
sp.run(['screencapture','-x',S+'/mesa.png'],timeout=20)
try: ve('abrir duas vezes não duplica',dois.wait(12)==0)
except sp.TimeoutExpired: dois.kill(); ve('abrir duas vezes não duplica',False)
try: p.wait(80)
except sp.TimeoutExpired: p.kill()
l=LOG()[k:]; print(l)
for x in re.findall(r'PROVA (ok|FALHA) (.*)',l): ve('tela: '+x[1],x[0]=='ok')
ve('roteiro da tela chegou ao fim','PROVA FIM' in l,l); rec=open(g+'/recebeu.txt').read() if os.path.exists(g+'/recebeu.txt') else ''; ch=re.search('chave ([0-9a-f]{32})\n',rec); ve('o jogo recebeu a conta',ch and 'nome Bruna_2\n' in rec and 'args -oi 1' in rec,rec); ve('senha e email fora do registro','segredo' not in LOG() and 'bruna@' not in LOG()); cd=R+'/conta.dat'; ve('passe só pra este usuário, sem senha',os.path.exists(cd) and os.stat(cd).st_mode&0o77==0 and 'segredo' not in open(cd).read())
if ch: d=__import__('json').load(open(cd)); ve('mesma chave que o Windows calcula',hashlib.sha256((d['chave']+'|jangada').encode()).hexdigest()[:32]==ch.group(1))
if os.path.exists(T+'/conta.js.png'): shutil.copy(T+'/conta.js.png',S+'/tela_conversa.png')
k=len(LOG()); r(X(ap),'-raiz',R,'-fonte',U+'b','-prova',T+'/volta.js'); l=LOG()[k:]; ve('continua na conta ao reabrir, e sai',l.count('ok ')>=2 and 'FALHA' not in l,l); ve('sair apaga o passe',not os.path.exists(cd))
if os.path.exists(T+'/volta.js.png'): shutil.copy(T+'/volta.js.png',S+'/tela_criar.png')
# tela nova quebrada: volta pra que veio dentro do app
shutil.copytree(tela2,T+'/tela4'); open(T+'/tela4/tela.js','w').write('quebrou('); publica(W+'/t',3,T+'/v2/Lab 404.app',T+'/tela4',T+'/build2'); open(T+'/nada.js','w').write('return "ok abriu "+document.querySelectorAll("button").length'); k=len(LOG()); r(X(ap),'-raiz',R,'-fonte',U+'t','-prova',T+'/nada.js',t=60); l=LOG()[k:]; ve('tela quebrada não deixa ninguém na mão','voltei pra que veio no app' in l and 'PROVA FIM ok' in l,l)
# baixado em Downloads: muda pra Aplicativos sozinho e tira a marca de baixado
b=T+'/Downloads/Lab 404.app'; copia(T+'/v2/Lab 404.app',b); casa='/Applications/Lab 404.app'
if os.path.exists(casa): ve('Mac limpo pra prova de instalar',False)
else:
    r('xattr','-w','com.apple.quarantine','0081;00000000;Safari;',b+'/Contents/Info.plist'); r(X(b),t=30); time.sleep(5); l=LOG(os.path.expanduser('~/Library/Application Support/Lab404')); ve('se muda pra Aplicativos',iguais(b,casa) and 'instalado em' in l,l); ve('sem marca de baixado',"quarantine" not in r('xattr','-lr',casa).stdout); ve('o instalado abriu',r('pgrep','-f',casa).stdout!='',l); sp.run(['screencapture','-x',S+'/mesa_instalado.png'],timeout=20); r('pkill','-f',casa); time.sleep(1)
r('xattr','-w','com.apple.quarantine','0081;00000000;Safari;',b); print('Gatekeeper com o app baixado:',r('spctl','-a','-vv',b).stderr.strip().replace('\n',' | '))
sv.kill(); shutil.copy(R+'/launcher.log',S+'/launcher.log'); shutil.rmtree(T); print(f'PROVA MAC {bons} ok, {ruins} falhas'); sys.exit(ruins>0)
