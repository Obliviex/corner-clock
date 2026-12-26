// Draws the time in each of the app's themes. Sizes are in em, so a clock is as big as its font-size.
export const THEMES = ['Liquid Glass', 'Frost', 'Bubbles', 'Pixel', 'Glow', 'Aurora', 'Flip', 'Digital']

const make = (tag, className, text) => {
  const el = document.createElement(tag)
  if (className) el.className = className
  if (text !== undefined) el.textContent = text
  return el
}
const svg = (w, h, inside, className) => {
  const box = make('span', className)
  box.innerHTML = `<svg viewBox="0 0 ${w} ${h}" style="aspect-ratio:${w}/${h}">${inside}</svg>`
  return box
}

// ---- pixel: a bitmap face with two-pixel strokes. One number per row, 7 blocks wide ----
const PIXELS = [
  [62, 127, 99, 99, 99, 99, 99, 99, 99, 127, 62], [3, 7, 15, 3, 3, 3, 3, 3, 3, 3, 3], [62, 127, 99, 3, 7, 14, 28, 56, 112, 127, 127], [62, 127, 99, 3, 31, 30, 3, 3, 99, 127, 62],
  [7, 15, 27, 51, 99, 99, 127, 127, 3, 3, 3], [127, 127, 96, 96, 126, 127, 3, 3, 99, 127, 62], [62, 127, 96, 96, 126, 127, 99, 99, 99, 127, 62], [127, 127, 3, 3, 6, 6, 12, 12, 24, 24, 24],
  [62, 127, 99, 99, 62, 127, 99, 99, 99, 127, 62], [62, 127, 99, 99, 99, 127, 63, 3, 3, 127, 62]]
const COLON = [0, 0, 3, 3, 0, 0, 0, 3, 3, 0, 0]
function pixels(text) {
  let x = 0
  let path = ''
  for (const c of text) {
    const wide = c === ':' ? 2 : c === '1' ? 4 : 7
    ;(c === ':' ? COLON : PIXELS[c]).forEach((bits, y) => { for (let i = 0; i < wide; i++) if (bits >> (wide - 1 - i) & 1) path += `M${x + i} ${y}h1v1h-1z` })
    x += wide + 2
  }
  return svg(x - 2, 11, `<path shape-rendering="crispEdges" d="${path}"/>`, 'bitmap')
}

// ---- digital: top, top right, bottom right, bottom, bottom left, top left, middle ----
const ON = ['012345', '12', '01643', '01623', '5612', '05623', '054326', '012', '0123456', '012356']
const across = (y) => `7.1,${y} 12.6,${y - 5.5} 65.4,${y - 5.5} 70.9,${y} 65.4,${y + 5.5} 12.6,${y + 5.5}`
const down = (x, a, b) => `${x},${a + 1.6} ${x + 5.5},${a + 7.1} ${x + 5.5},${b - 7.1} ${x},${b - 1.6} ${x - 5.5},${b - 7.1} ${x - 5.5},${a + 7.1}`
const SEGMENTS = [across(5.5), down(72.5, 5.5, 69), down(72.5, 69, 132.5), across(132.5), down(5.5, 69, 132.5), down(5.5, 5.5, 69), across(69)]
const segments = (c) => svg(78, 138, SEGMENTS.map((p, i) => `<polygon points="${p}"${ON[c].includes(i) ? ' class="lit"' : ''}/>`).join(''), 'seg')

// ---- liquid glass: the digits are cut out of a pane that blurs what is behind it ----
function liquid(text) {
  const size = 300
  const room = 60
  const font = `600 ${size}px "Roboto Condensed", system-ui, sans-serif`
  const canvas = () => { const c = make('canvas'); const g = c.getContext('2d'); return [c, g] }
  const [cut, g] = canvas()
  g.font = font
  g.letterSpacing = '-5px'
  // the colon belongs in the middle of the digits, not on the line they stand on
  const parts = text.split(/(:)/)
  const widths = parts.map((p) => g.measureText(p).width * (p === ':' ? 0.93 : 0.985))
  const width = Math.ceil(widths.reduce((a, b) => a + b, 0))
  const tall = Math.ceil(size * 0.72)
  const write = (g, dx = 0, dy = 0) => {
    let x = room + dx
    parts.forEach((p, i) => { g.fillText(p, x, room + tall + dy - (p === ':' ? size * 0.085 : 0)); x += widths[i] })
  }
  const [edge, e] = canvas()
  for (const [c, k] of [[cut, g], [edge, e]]) { c.width = width + room * 2; c.height = tall + room * 2; k.font = font; k.letterSpacing = '-5px'; k.fillStyle = '#fff' }
  write(g)
  // a thin line of light where the glass faces up, and a fainter one below
  const rim = (dx, dy, strength) => {
    const [c, k] = canvas()
    c.width = edge.width; c.height = edge.height; k.font = font; k.letterSpacing = '-5px'; k.fillStyle = `rgb(255 255 255 / ${strength})`
    write(k); k.globalCompositeOperation = 'destination-out'; k.fillStyle = '#000'; write(k, dx, dy)
    return c
  }
  e.shadowColor = 'rgb(8 14 40 / .3)'; e.shadowBlur = 34; e.shadowOffsetY = 12
  write(e)
  e.shadowColor = 'transparent'; e.globalCompositeOperation = 'destination-out'; write(e)
  e.globalCompositeOperation = 'source-over'
  e.drawImage(rim(1.6, 2.6, 0.85), 0, 0); e.drawImage(rim(-1.2, -2, 0.4), 0, 0)
  const box = make('span', 'main')
  box.style.width = `${edge.width / 176}em`
  box.style.aspectRatio = `${edge.width} / ${edge.height}`
  const pane = make('i')
  pane.style.maskImage = pane.style.webkitMaskImage = `url(${cut.toDataURL()})`
  box.append(edge, pane)
  return box
}

/** Fills `el` with the time. AM and PM are left out, as in the app. */
export function draw(el, theme, text, again = false) {
  if (!again && el.dataset.theme === theme && el.dataset.text === text) return
  const before = el.dataset.theme === theme ? (el.dataset.text ?? '').match(/\d+/g) ?? [] : []
  el.dataset.theme = theme
  el.dataset.text = text
  const [hours = '', minutes = ''] = text.match(/\d+/g) ?? []
  const time = `${hours}:${minutes}`
  const face = make('span', `face ${theme.split(' ')[0].toLowerCase()}`)
  const colon = () => make('b', 'colon', ':')
  const digits = (s, className) => [...s].map((c) => make('span', className, c))
  switch (theme) {
    case 'Liquid Glass': face.append(liquid(time)); break
    case 'Bubbles': face.append(...digits(hours, 'drop'), make('b', 'dots'), ...digits(minutes, 'drop')); break
    case 'Pixel': face.append(pixels(time)); break
    case 'Flip': [hours, minutes].forEach((s, i) => { const card = make('span', 'card'); card.append(make('span', before.length && before[i] !== s ? 'turn' : '', s)); face.append(card) }); break
    case 'Digital': face.append(...[...hours].map(segments), make('b', 'dots'), ...[...minutes].map(segments)); break
    default: { const words = make('span', 'words'); words.append(hours, colon(), minutes); face.append(words) }
  }
  el.replaceChildren(face)
}
