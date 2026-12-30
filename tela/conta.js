'use strict'
// Conta, amigos e chat no Mac: as mesmas regras do Conta.cs (Windows). Quem fala com a internet é o programa (ponte 'vai'), só com o endereço do conta.txt. A senha nunca é guardada nem escrita no registro.
class ContaErro extends Error { constructor(cod, http) { super(cod+' ('+http+')'); this.cod = cod; this.http = http } }
const DIZ = { sem_internet: 'Sem resposta agora. Confere a internet.', saiu: 'Entra de novo na tua conta.', invalid_credentials: 'Email ou senha não batem.', user_already_exists: 'Esse email já tem conta. É só entrar.', email_exists: 'Esse email já tem conta. É só entrar.',
  weak_password: 'Senha fraca. Usa 8 letras ou mais, com número.', email_address_invalid: 'Esse email não foi aceito. Confere se está certo.', validation_failed: 'Esse email não foi aceito. Confere se está certo.', email_address_not_authorized: 'Esse email não foi aceito. Confere se está certo.', email_not_confirmed: 'Falta confirmar o email dessa conta.', signup_disabled: 'Conta nova está fechada agora.', email_provider_disabled: 'Conta nova está fechada agora.',
  nome_usado: 'Esse nome já é de outra pessoa.', nome_invalido: 'Usa de 3 a 16 letras, números ou _ , sem espaço nem acento.', nome_nao_existe: 'Não achei ninguém com esse nome.', sou_eu: 'Esse nome é o teu.', ja_amigo: 'Vocês já são amigos.', muitos_pedidos: 'Tem pedido demais esperando resposta.', nao_amigo: 'Vocês não são mais amigos.', devagar: 'Calma, espera uns segundos.', texto_invalido: 'A mensagem pode ter até 500 letras.' }
const diz = e => Object.hasOwn(DIZ, e.cod) ? DIZ[e.cod] : e.http === 429 ? 'Tentativas demais. Espera uns minutos.' : 'Não deu certo agora. Tenta de novo.'
const txt = v => typeof v === 'string' ? v : null, lista = v => Array.isArray(v) ? v : []

class Conta {
  constructor(ponte, mudou) { Object.assign(this, { ponte, mudou, modo: 'desligada', janela: '', erro: '', aviso: '', nome: '', amigos: [], pedidos: [], enviados: [], falas: [], falandoId: null, falando: '', falandoLigado: false, falandoLinha: '', livre: true, jogando: () => null, acesso: null, renova: null, chaveMinha: '', vence: 0, turno: 0, ultimo: '', ultimaFala: 0, vendo: false, lendo: false, tirarId: null, fila: Promise.resolve() }) }
  liga(tem, passe) { if (!tem) return; this.modo = 'fora'; if (passe && txt(passe.renova)) { this.renova = passe.renova; this.chaveMinha = txt(passe.chave) || ''; this.nome = txt(passe.nome) || ''; this.modo = 'dentro' } this.mudou() }
  log(s) { this.ponte('log', { texto: 'CONTA '+s }) }
  poeJanela(j) { this.janela = j; this.erro = this.aviso = ''; this.mudou() }

  async vai(rel, corpo, passe) {
    let r; try { r = await this.ponte('vai', { rel, corpo: JSON.stringify(corpo), passe: passe || null }) } catch { throw new ContaErro('sem_internet', 0) } if (!r || !r.http) throw new ContaErro('sem_internet', 0)
    let d = null; try { if (r.corpo) d = JSON.parse(r.corpo) } catch { if (r.http < 400) throw new ContaErro('resposta_estranha', 200) }   // não era json: wi-fi com página de login
    if (r.http >= 400) throw new ContaErro(d && (txt(d.error_code) || txt(d.message)) || 'erro', r.http); if (r.http >= 300) throw new ContaErro('resposta_estranha', r.http); return d
  }
  guarda(d) { const a = d && txt(d.access_token), r = d && txt(d.refresh_token); if (!a || !r) return false; this.acesso = a; this.renova = r; this.vence = Date.now()+((d.expires_in > 0 ? d.expires_in : 3600)-60)*1000; this.grava(); return true }
  grava() { this.ponte('guarda', { passe: this.renova ? { renova: this.renova, chave: this.chaveMinha, nome: this.nome } : null }) }
  passe() {   // um de cada vez: dois renovando juntos derrubam a sessão
    const f = async () => {
      if (!this.renova) throw new ContaErro('saiu', 401); if (this.acesso && Date.now() < this.vence) return this.acesso; const r = this.renova; let d
      try { d = await this.vai('/auth/v1/token?grant_type=refresh_token', { refresh_token: r }) } catch (e) { if (e.http >= 400 && e.http < 500 && e.http !== 429 && e.http !== 408) throw new ContaErro('saiu', 401); throw e }
      if (this.renova !== r) throw new ContaErro('saiu', 401); if (!this.guarda(d)) throw new ContaErro('resposta_estranha', 200); return this.acesso
    }; const p = this.fila.then(f, f); this.fila = p.catch(() => {}); return p
  }
  async rpc(f, corpo) { for (let vez = 0; ; vez++) { const p = await this.passe(); try { return await this.vai('/rest/v1/rpc/'+f, corpo, p) } catch (e) { if (e.http !== 401 || vez > 0) throw e; if (this.acesso === p) this.acesso = null } } }
  esquece() { this.turno++; this.acesso = this.renova = null; this.ultimo = this.chaveMinha = this.nome = ''; this.amigos = []; this.pedidos = []; this.enviados = []; this.cala(); this.modo = 'fora'; this.grava(); this.mudou() }
  cala() { this.falandoId = null; this.falando = this.falandoLinha = ''; this.falandoLigado = false; this.ultimaFala = 0; this.falas = []; this.mudou() }

  async ver() {
    if (!this.renova || this.vendo) return; this.vendo = true; const t = this.turno
    try { const d = await this.rpc('painel', { p_jogo: this.jogando() }); if (t === this.turno) this.mostra(d) } catch (e) { if (t === this.turno && e.cod === 'saiu') { this.esquece(); this.poeJanela('entrar'); this.erro = diz(e); this.mudou() } else this.log('painel: '+e.message) } finally { this.vendo = false }
  }
  mostra(d) {
    const n = d && txt(d.nome); if (!n) { if (this.janela !== 'nome') this.poeJanela('nome'); return } const k = txt(d.chave) || ''; const outro = this.nome !== n || this.chaveMinha !== k; this.nome = n; this.chaveMinha = k; if (outro) this.grava(); const cru = JSON.stringify(d); if (cru === this.ultimo) return; this.ultimo = cru
    this.amigos = lista(d.amigos).map(a => ({ id: String(a.id), nome: String(a.nome), ligado: a.ligado === true, linha: a.ligado !== true ? 'Fora' : txt(a.jogo) ? 'Jogando '+a.jogo : 'No launcher', novas: a.id === this.falandoId ? 0 : a.novas|0 })); this.pedidos = lista(d.pedidos).map(p => ({ id: String(p.id), nome: String(p.nome) })); this.enviados = lista(d.enviados).filter(txt)
    if (this.falandoId) { const a = this.amigos.find(x => x.id === this.falandoId); if (!a) this.cala(); else { this.falandoLigado = a.ligado; this.falandoLinha = a.linha } } this.mudou()
  }
  async ler() {
    const id = this.falandoId; if (!id || this.lendo) return; this.lendo = true
    try {
      const l = await this.rpc('conversa', { p_id: id, p_depois: this.ultimaFala }); if (id !== this.falandoId || !lista(l).length) return
      for (const m of l) { if (m.id <= this.ultimaFala) continue; this.ultimaFala = m.id; const q = new Date(m.quando), z = n => String(n).padStart(2, '0'), h = z(q.getHours())+':'+z(q.getMinutes()); this.falas.push({ texto: String(m.texto), meu: m.meu === true, hora: q.toDateString() === new Date().toDateString() ? h : z(q.getDate())+'/'+z(q.getMonth()+1)+' '+h }) }
      this.falas = this.falas.slice(-200); this.mudou()
    } catch (e) { if (e.cod === 'nao_amigo' && id === this.falandoId) this.cala(); else this.log('conversa: '+e.message) } finally { this.lendo = false; if (this.falandoId && this.falandoId !== id) this.ler() }   // trocou de amigo no meio: lê o novo já
  }

  async faz(tag, campo, limpa) {
    const [a, b, id] = tag.split(' '), q = a+' '+b; if (!b || this.modo === 'desligada') return
    if (q === 'janela fecha') { if (!this.livre) return; limpa('senha'); if (this.janela === 'nome' && !this.nome) await this.sai(); return this.poeJanela('') } if (q === 'janela abre') { limpa('senha'); return this.poeJanela(id) }
    if (q === 'conversa fecha') { this.erro = ''; return this.cala() } if (q === 'amigo abre') { const x = this.amigos.find(x => x.id === id); if (!x) return; this.cala(); this.falandoId = id; this.falando = x.nome; this.falandoLigado = x.ligado; this.falandoLinha = x.linha; this.erro = ''; this.ultimo = ''; this.mudou(); await this.ler(); return this.ver() }
    if (q === 'amigo tirar') { this.tirarId = this.falandoId; return this.poeJanela('tirar') } if (!this.livre) return; this.livre = false; this.erro = this.aviso = ''; this.mudou(); let ver = false
    try {
      if (q === 'conta entrar' || q === 'conta criar') {
        const nova = b === 'criar', email = campo('email').trim(), senha = campo('senha'); if (!email.includes('@') || email.length < 5) { this.erro = 'Escreve teu email.'; return } if (senha.length < (nova ? 8 : 1)) { this.erro = nova ? 'A senha precisa de 8 letras ou mais.' : 'Escreve tua senha.'; return }
        const d = await this.vai(nova ? '/auth/v1/signup' : '/auth/v1/token?grant_type=password', { email, password: senha }); limpa('senha'); if (!this.guarda(d)) { this.aviso = 'Conta criada. Abre o link que chegou no teu email e depois entra aqui.'; return }
        this.turno++; this.modo = 'dentro'; this.poeJanela(''); this.log('entrou'); ver = true
      } else if (q === 'conta nome') { this.nome = txt(await this.rpc('por_nome', { p_nome: campo('apelido') })) || ''; this.poeJanela(''); ver = true }
      else if (q === 'conta sair') { await this.sai(); this.poeJanela('') }
      else if (q === 'conta apagar') { await this.rpc('apagar_conta', {}); this.log('apagada a pedido'); this.esquece(); this.poeJanela('') }
      else if (q === 'amigo pedir') { const n = campo('amigo').trim(); if (!n) { this.erro = 'Escreve o nome do teu amigo.'; return } const r = await this.rpc('pedir', { p_nome: n }); limpa('amigo'); this.aviso = r === 'aceita' ? 'Pronto, agora vocês são amigos.' : 'Pedido enviado.'; ver = true }
      else if (q === 'amigo aceita' || q === 'amigo recusa') { await this.rpc('responder', { p_id: id, p_aceita: b === 'aceita' }); ver = true }
      else if (q === 'amigo tira') { await this.rpc('tirar', { p_id: this.tirarId }); this.cala(); this.poeJanela(''); ver = true }
      else if (q === 'conversa manda') { const t = campo('texto').trim(); if (!t || !this.falandoId) return; await this.rpc('mandar', { p_id: this.falandoId, p_texto: t }); limpa('texto'); await this.ler() }
    } catch (e) { this.log(q+': '+e.message); if (e.cod === 'saiu') { this.esquece(); this.poeJanela('entrar') } this.erro = diz(e) } finally { this.livre = true; this.mudou() }
    if (ver) { while (this.vendo) await new Promise(r => setTimeout(r, 50)); await this.ver() }
  }
  async sai() {   // encerra também no servidor
    const r = this.renova; let a = this.acesso; this.esquece(); this.log('saiu'); if (!r) return
    for (let vez = 0; vez < 2; vez++) try { if (!a || vez) a = txt((await this.vai('/auth/v1/token?grant_type=refresh_token', { refresh_token: r }) || {}).access_token); await this.vai('/auth/v1/logout?scope=local', {}, a); return } catch (e) { if (e.http !== 401 && e.http !== 403) return }
  }
}
