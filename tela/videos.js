'use strict'
// Últimos vídeos do canal, com as mesmas regras do Videos.cs (Windows). O programa busca a lista e as capas; aqui só entra texto, e o endereço é sempre montado pelo programa.
let videos = []
function diaDe(d, hoje) { const z = x => new Date(x.getFullYear(), x.getMonth(), x.getDate()), n = Math.round((z(hoje)-z(d))/864e5); return n <= 0 ? 'hoje' : n === 1 ? 'ontem' : n < 7 ? `há ${n} dias` : n < 14 ? 'há 1 semana' : n < 31 ? `há ${Math.floor(n/7)} semanas` : d.toLocaleDateString('pt-BR') }
function leVideos(xml, hoje) {
  if (/<!DOCTYPE/i.test(xml)) throw Error('lista recusada'); const x = new DOMParser().parseFromString(xml, 'text/xml'); if (x.getElementsByTagName('parsererror').length) throw Error('lista ilegível')
  const um = (e, n) => e.getElementsByTagNameNS('*', n)[0]
  return [...x.getElementsByTagNameNS('http://www.w3.org/2005/Atom', 'entry')].map(e => { const id = um(e, 'videoId')?.textContent || '', dia = new Date(um(e, 'published')?.textContent || ''), t = (um(e, 'title')?.textContent || '').trim(); return { id, dia, titulo: (t.replace(/\s*#[\p{L}\p{N}_]+/gu, '').trim() || t).slice(0, 120), curto: (um(e, 'link')?.getAttribute('href') || '').includes('/shorts/'), quando: isNaN(dia) ? '' : diaDe(dia, hoje) } })
    .filter(v => /^[A-Za-z0-9_-]{11}$/.test(v.id) && !isNaN(v.dia) && v.titulo).sort((a, b) => b.dia-a.dia).slice(0, 9)
}
async function verVideos() {
  try { const l = leVideos(await ponte('videos') || '', new Date()); if (!l.length) throw Error('lista vazia'); for (const v of l) { try { v.capa = await ponte('capa', { id: v.id }) } catch {} } videos = l } catch (e) { ponte('log', { texto: 'VIDEOS '+(e.message || e) }) }   // sem internet: fica o que já estava
  $('#v-aviso').textContent = 'Não consegui ver os vídeos agora.'; $('#v-aviso').hidden = videos.length > 0; const foto = (e, v) => { if (v.capa) e.style.backgroundImage = `url("${v.capa}")` }
  $('#lista-videos').replaceChildren(...videos.map(v => { const b = el('button', 'video'), i = el('i'); b.dataset.faz = 'video '+v.id; foto(i, v); b.append(i, el('b', '', v.titulo), el('small', '', v.quando)); return b }))
  const u = videos.find(v => !v.curto) || videos[0], c = $('#ultimo'); c.hidden = !u; if (u) { c.dataset.faz = 'video '+u.id; foto(c.querySelector('i'), u); c.querySelector('small').textContent = 'Último vídeo, '+u.quando; c.querySelector('b').textContent = u.titulo }
}
function assiste(id) { if (id === 'inscreve') ponte('inscreve'); else { const v = videos.find(x => x.id === id); if (v) ponte('assiste', { id, curto: v.curto }) } }
