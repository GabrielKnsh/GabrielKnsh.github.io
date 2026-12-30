'use strict'
// Liga a tela ao programa. ponte(nome, dados) pede algo ao Lab404.swift; ele manda o estado por window.recebe(...).
const $ = s => document.querySelector(s), $$ = s => [...document.querySelectorAll(s)]
const ponte = window.webkit?.messageHandlers?.lab ? (n, d) => window.webkit.messageHandlers.lab.postMessage({ faz: n, ...d }) : (n, d) => window.ponteFalsa(n, d || {})
const el = (tag, classe, texto) => { const e = document.createElement(tag); if (classe) e.className = classe; if (texto != null) e.textContent = texto; return e }
const icone = (id, faz, titulo, classe) => { const b = el('button', 'icone '+(classe || '')); b.dataset.faz = faz; b.title = titulo; b.setAttribute('aria-label', titulo); const s = document.createElementNS('http://www.w3.org/2000/svg', 'svg'), u = document.createElementNS('http://www.w3.org/2000/svg', 'use'); u.setAttribute('href', '#i-'+id); s.append(u); b.append(s); return b }
let jogos = [], jogo = null, est = { status: 'Conferindo', botao: 'JOGAR', pode: false, ocupado: false, problema: false, progresso: 0, versao: '', aberto: false }, abertoNome = null
const conta = new Conta(ponte, pinta)

function escala() { const k = Math.min(innerWidth/1280, innerHeight/720); $('#tudo').style.transform = `translate(${(innerWidth-1280*k)/2}px,${(innerHeight-720*k)/2}px) scale(${k})` }
function aba(n) { $$('main>section').forEach(s => s.hidden = s.id !== 'p-'+n); $$('#abas button').forEach(b => b.setAttribute('aria-selected', b.dataset.aba === n)) }
const nota = n => { const d = el('div', 'nota'); d.append(el('b', '', n.t), el('p', '', n.x)); return d }
function escolhe(j) {
  jogo = j; $('#fundo').style.backgroundImage = `url("${j.arte}")`; $('#logo').hidden = !j.logo; if (j.logo) { $('#logo').src = j.logo; $('#logo').alt = j.nome } $('#semlogo').textContent = j.logo ? '' : j.nome; $('#texto-jogo').textContent = j.texto; $('#data').textContent = j.data || ''
  const vazio = t => [el('p', 'fraco', t)]; $('#lista-curta').replaceChildren(...j.noticias.length ? j.noticias.slice(0, 4).map(nota) : vazio('Ainda não tem notícia desse jogo.')); $('#lista-toda').replaceChildren(...j.noticias.length ? j.noticias.map(nota) : vazio('Ainda não tem notícia desse jogo.'))
  $('#lista-teclas').replaceChildren(...j.teclas.length ? j.teclas.map(c => { const d = el('div', 'tecla'); d.append(el('b', '', c.t), el('span', '', c.f)); return d }) : vazio('Os controles desse jogo ainda não estão aqui.')); $$('.jogo').forEach((b, i) => b.setAttribute('aria-pressed', jogos[i] === j))
}
window.recebe = e => { Object.assign(est, e); pintaEstado() }
function pintaEstado() {
  $('#status').textContent = est.status; $('#versao').textContent = est.versao; $('#botao').textContent = est.botao; $('#jogar').disabled = !est.pode; $('#jogar').classList.toggle('longo', est.botao.length > 12); $('#luz').className = est.problema ? 'problema' : est.ocupado ? 'ocupado' : ''; $('#barra').hidden = !est.ocupado; $('#barra i').style.width = est.progresso*100+'%'; if (!est.aberto) abertoNome = null
}
function pessoa(a) { const b = el('button', 'pessoa'+(a.ligado ? ' on' : '')); b.dataset.faz = 'amigo abre '+a.id; const d = el('div'); d.append(el('b', '', a.nome), el('small', '', a.linha)); b.append(el('i'), d); if (a.novas) b.append(el('em', '', a.novas)); return b }
let falasAntes = 0, falandoAntes = null, janelaAntes = ''
function pinta() {
  const c = conta; $('#a-desligada').hidden = c.modo !== 'desligada'; $('#a-fora').hidden = c.modo !== 'fora'; $('#a-dentro').hidden = $('#acoes').hidden = c.modo !== 'dentro'; $('#a-vazio').hidden = c.amigos.length+c.pedidos.length+c.enviados.length > 0
  $('#lista-amigos').replaceChildren(...c.pedidos.map(p => { const l = el('div', 'pessoa pedido'), d = el('div'); d.append(el('b', '', p.nome), el('small', '', 'Quer ser teu amigo')); l.append(d, icone('sim', 'amigo aceita '+p.id, 'Aceitar', 'sim'), icone('x', 'amigo recusa '+p.id, 'Recusar')); return l }), ...c.amigos.map(pessoa), ...c.enviados.length ? [Object.assign(el('p', '', 'Esperando resposta: '+c.enviados.join(', ')), { id: 'enviados' })] : [])
  $('#conversa').hidden = !c.falandoId; $('#c-nome').textContent = c.falando; $('#c-linha').textContent = c.falandoLinha; $('#c-linha').className = c.falandoLigado ? 'on' : ''
  if (c.falandoId !== falandoAntes || c.falas.length !== falasAntes || c.falas.length === 200) { falasAntes = c.falas.length; $('#falas').replaceChildren(...c.falas.length ? c.falas.map(f => { const d = el('div', 'fala'+(f.meu ? ' meu' : ''), f.texto); d.append(el('small', '', f.hora)); return d }) : [el('p', '', 'Nada aqui ainda. Manda um oi.')]); $('#falas').scrollTop = 1e9 }
  $('#cortina').hidden = !c.janela; $$('[data-janela]').forEach(d => d.hidden = !d.dataset.janela.split(' ').includes(c.janela)); $$('[data-so]').forEach(d => d.hidden = d.dataset.so !== c.janela); $$('[data-erro]').forEach(e => e.textContent = c.erro); $$('[data-aviso]').forEach(e => e.textContent = c.aviso); $$('.cheio').forEach(b => b.disabled = !c.livre); $('#meu-nome').textContent = c.nome; $('#tirar-nome').textContent = 'Tirar '+c.falando+'?'
  if (c.janela !== janelaAntes) { janelaAntes = c.janela; const f = { entrar: '#email', criar: '#email', nome: '#apelido', amigo: '#amigo' }[c.janela]; if (f) $(f).focus() } if (c.falandoId !== falandoAntes) { falandoAntes = c.falandoId; if (c.falandoId) $('#texto').focus() }
}
const campo = n => $('#'+n).value, limpa = n => { $('#'+n).value = '' }
function faz(t) { if (t === 'conferir') ponte('conferir'); else if (t.startsWith('video ')) assiste(t.slice(6)); else conta.faz(t, campo, limpa).catch(e => ponte('log', { texto: 'ERRO conta: '+e.message })) }
function joga() { if (!jogo || !est.pode) return; abertoNome = jogo.nome; ponte('jogar', { app: jogo.abrir, chave: conta.chaveMinha, nome: conta.nome }) }

document.addEventListener('click', e => { const b = e.target.closest('button'); if (!b || b.disabled) return; if (b.id === 'jogar') joga(); else if (b.dataset.aba) aba(b.dataset.aba); else if (b.dataset.faz) faz(b.dataset.faz) })
document.addEventListener('keydown', e => {
  if (e.key === 'Escape') { if (conta.janela) faz('janela fecha'); else if (conta.falandoId) faz('conversa fecha') } else if (e.key === 'Enter' && !e.isComposing) { const t = e.target.dataset?.enter; if (t) { e.preventDefault(); faz(t === 'conta' ? 'conta '+conta.janela : t) } else if (e.target.tagName !== 'BUTTON' && !conta.janela) joga() }
  else if (e.key === 'Tab' && conta.janela) { const l = $$('#janela button,#janela input').filter(x => x.offsetParent && !x.disabled), i = l.indexOf(document.activeElement); e.preventDefault(); if (l.length) l[(i+(e.shiftKey ? -1 : 1)+l.length)%l.length].focus() }
})
document.addEventListener('contextmenu', e => { if (e.target.tagName !== 'INPUT') e.preventDefault() }); $('#arrasta').addEventListener('mousedown', () => ponte('arrasta')); addEventListener('resize', escala)
;(async () => {
  escala(); aba('inicio'); pinta(); pintaEstado(); jogos = await (await fetch('jogos.json')).json(); $('#jogos').replaceChildren(...jogos.map(j => { const b = el('button', 'jogo'), s = el('span'), i = el('img'); i.src = j.icone; i.alt = ''; s.append(i); b.append(s, j.nome); b.onclick = () => escolhe(j); return b })); escolhe(jogos[0])
  const p = await ponte('pronta'); window.recebe(p.estado); conta.jogando = () => est.aberto ? abertoNome || 'um jogo' : null; conta.liga(p.temConta, p.passe); conta.ver(); verVideos(); setInterval(verVideos, 1800000); let viu = Date.now()
  setInterval(() => { if (!document.hidden && conta.falandoId) conta.ler(); if (Date.now()-viu >= (document.hidden ? 60000 : 25000)) { viu = Date.now(); conta.ver() } }, 3000); document.addEventListener('visibilitychange', () => { if (!document.hidden) { viu = Date.now(); conta.ver() } }); window.telaPronta = true
})()
