"""Supabase de mentira, só pra prova (testar_conta.sh): as mesmas rotas e respostas, na memória, só em 127.0.0.1. Bia_robo aceita todo pedido, manda uma mensagem e responde a primeira que chegar."""
import json, sys, secrets, datetime, re
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import threading
T=threading.Lock(); contas={}; passes={}; renova={}; perfis={'b':'Bia_robo'}; amigos=set(); pedidos=[]; msgs=[]; jogo={}; cfg={'dura':3600}
agora=lambda: datetime.datetime.now(datetime.timezone.utc).isoformat()
class E(Exception): pass
def sessao(u): a,r='passe_'+secrets.token_hex(8),'renova_'+secrets.token_hex(8); passes[a]=u; renova[r]=u; return {'access_token':a,'token_type':'bearer','expires_in':cfg['dura'],'refresh_token':r,'user':{'id':u}}
class S(BaseHTTPRequestHandler):
    def log_message(s,*a): pass
    def diz(s,c,o):
        b=b'' if o is None else json.dumps(o).encode(); s.send_response(204 if o is None and c==200 else c); s.send_header('Content-Type','application/json'); s.send_header('Content-Length',str(len(b))); s.end_headers(); s.wfile.write(b)
    def do_POST(s):
        d=json.loads(s.rfile.read(int(s.headers.get('Content-Length',0))) or b'{}'); p=s.path
        with T:
            if p=='/prova/venceu': passes.clear(); return s.diz(200,{})            # todos os passes vencem
            if p=='/prova/expulsa': passes.clear(); renova.clear(); return s.diz(200,{})
            if p=='/prova/jogo': return s.diz(200,{'jogo':jogo})
            if s.headers.get('apikey')!='sb_publishable_prova': return s.diz(401,{'message':'Invalid API key'})
            if p=='/auth/v1/signup':
                if d['email'] in contas: return s.diz(422,{'code':422,'error_code':'user_already_exists','msg':'x'})
                u='u'+secrets.token_hex(4); contas[d['email']]=(d['password'],u); return s.diz(200,sessao(u))
            if p=='/auth/v1/token?grant_type=password':
                c=contas.get(d['email']); return s.diz(200,sessao(c[1])) if c and c[0]==d['password'] else s.diz(400,{'code':400,'error_code':'invalid_credentials','msg':'x'})
            if p=='/auth/v1/token?grant_type=refresh_token':
                u=renova.pop(d['refresh_token'],None); return s.diz(200,sessao(u)) if u else s.diz(400,{'code':400,'error_code':'refresh_token_not_found','msg':'x'})
            u=passes.get((s.headers.get('Authorization') or '')[7:])
            if not u: return s.diz(401,{'code':'PGRST301','message':'JWT expired'})
            if p.startswith('/auth/v1/logout'): [renova.pop(k) for k,v in list(renova.items()) if v==u]; return s.diz(200,None)
            try: return s.diz(200,getattr(s,'r_'+p.rsplit('/',1)[1])(u,d))
            except E as e: return s.diz(400,{'code':'P0001','message':str(e)})
    def r_por_nome(s,u,d):
        n=(d['p_nome'] or '').strip()
        if not re.fullmatch('[A-Za-z0-9_]{3,16}',n): raise E('nome_invalido')
        if any(v.lower()==n.lower() and k!=u for k,v in perfis.items()): raise E('nome_usado')
        perfis[u]=n; return n
    def r_painel(s,u,d):
        if u not in perfis: return {'nome':None}
        jogo[u]=d['p_jogo']; return {'nome':perfis[u],'chave':'chave_'+u,'amigos':[{'id':'b','nome':'Bia_robo','ligado':True,'jogo':'Corewake','novas':sum(m['para']==u and not m['lida'] for m in msgs)}] if u in amigos else [],'pedidos':[],'enviados':[]}
    def r_pedir(s,u,d):
        if d['p_nome'].strip().lower()!='bia_robo': raise E('nome_nao_existe')
        amigos.add(u); msgs.append({'id':len(msgs)+1,'de':'b','para':u,'texto':'cheguei','quando':agora(),'lida':False}); return 'pedido'
    def r_conversa(s,u,d):
        if u not in amigos: raise E('nao_amigo')
        r=[{'id':m['id'],'meu':m['de']==u,'texto':m['texto'],'quando':m['quando']} for m in msgs if u in (m['de'],m['para']) and m['id']>d['p_depois']]
        for m in msgs: m['lida']|=m['para']==u
        return r
    def r_mandar(s,u,d):
        msgs.append({'id':len(msgs)+1,'de':u,'para':'b','texto':d['p_texto'].strip(),'quando':agora(),'lida':False}); threading.Timer(1.5,lambda: msgs.append({'id':len(msgs)+1,'de':'b','para':u,'texto':'tudo','quando':agora(),'lida':False})).start()
    def r_tirar(s,u,d): amigos.discard(u)
    def r_responder(s,u,d): pass
    def r_apagar_conta(s,u,d): perfis.pop(u,None); amigos.discard(u); [contas.pop(k) for k,v in list(contas.items()) if v[1]==u]; [passes.pop(k) for k,v in list(passes.items()) if v==u]; [renova.pop(k) for k,v in list(renova.items()) if v==u]
ThreadingHTTPServer(('127.0.0.1',int(sys.argv[1])),S).serve_forever()
