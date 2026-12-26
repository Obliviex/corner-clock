// Draws the time in each of the app's themes. Sizes are in em, so a clock is as big as its font-size.
export const THEMES = ['Liquid Glass', 'Frost', 'Bubbles', 'Pixel', 'Glow', 'Aurora', 'Flip', 'Digital']

const make = (tag, className, text) => {
  const el = document.createElement(tag)
  if (className) el.className = className
  if (text !== undefined) el.textContent = text
  return el
}
const isDigit = (c) => c >= '0' && c <= '9'

/** "8:20 PM" is the big part and what stands beside it, in whichever order this language uses. */
function split(text) {
  const from = text.search(/\d/)
  const to = text.length - [...text].reverse().join('').search(/\d/)
  const before = text.slice(0, from).trim()
  return { main: text.slice(from, to).replace(/\s/g, ''), side: before || text.slice(to).trim(), first: !!before }
}

// ---- pixel letters: rows of 5, most significant block on the left ----
const PIXELS = {
  0: '0e11131519110e', 1: '040c040404040e', 2: '0e11010608101f', 3: '0e11010601110e', 4: '1111111f010101', 5: '1f101e0101110e',
  6: '0e10101e11110e', 7: '1f010204040404', 8: '0e11110e11110e', 9: '0e11110f01010e', A: '0e11111f111111', P: '1e11111e101010', M: '111b1515111111',
  ':': [0, 0, 1, 0, 1, 0, 0], '.': [0, 0, 0, 0, 0, 0, 1], h: '1010101e121212',
}
const rowsOf = (c) => typeof PIXELS[c] === 'string' ? PIXELS[c].match(/../g).map((x) => parseInt(x, 16)) : PIXELS[c]
function pixels(text, className) {
  const cell = 16
  const letters = [...text].filter((c) => PIXELS[c])
  const wide = (c) => (Array.isArray(PIXELS[c]) ? 1 : 5)
  const width = letters.reduce((n, c) => n + wide(c) + 1, -1)
  const canvas = make('canvas', className)
  canvas.width = (width + 0.5) * cell
  canvas.height = 7.5 * cell
  canvas.style.aspectRatio = `${canvas.width} / ${canvas.height}`
  const g = canvas.getContext('2d')
  for (const shadow of [true, false]) {
    let x = 0
    for (const c of letters) {
      const w = wide(c)
      rowsOf(c).forEach((bits, r) => {
        for (let i = 0; i < w; i++) {
          if (!(bits >> (w - 1 - i) & 1)) continue
          const px = (x + i) * cell
          const py = r * cell
          if (shadow) { g.fillStyle = 'rgb(0 0 0 / .55)'; g.fillRect(px + cell * 0.45, py + cell * 0.45, cell, cell); continue }
          const down = r / 6
          const box = (color, ...at) => { g.fillStyle = color; g.fillRect(...at) }
          box(`rgb(${115 - 84 * down} ${242 - 89 * down} 255)`, px, py, cell, cell)
          box('rgb(255 255 255 / .6)', px, py, cell, 3)
          box('rgb(255 255 255 / .35)', px, py, 3, cell)
          box('rgb(0 0 0 / .22)', px, py + cell - 3, cell, 3)
        }
      })
      x += w + 1
    }
  }
  return canvas
}

// ---- lit segments: top, top right, bottom right, bottom, bottom left, top left, middle ----
const ON = ['012345', '12', '01643', '01623', '5612', '05623', '054326', '012', '0123456', '012356']
const ACROSS = (y) => `11.5,${y} 20.5,${y - 9} 75.5,${y - 9} 84.5,${y} 75.5,${y + 9} 20.5,${y + 9}`
const DOWN = (x, a, b) => `${x},${a + 2.5} ${x + 9},${a + 11.5} ${x + 9},${b - 11.5} ${x},${b - 2.5} ${x - 9},${b - 11.5} ${x - 9},${a + 11.5}`
const SEGMENTS = [ACROSS(9), DOWN(87, 9, 85), DOWN(87, 85, 161), ACROSS(161), DOWN(9, 85, 161), DOWN(9, 9, 85), ACROSS(85)]
function segments(c) {
  const on = c === 'h' ? '5462' : ON[c]
  const box = make('span', 'seg')
  box.innerHTML = `<svg viewBox="0 0 96 170">${SEGMENTS.map((p, i) => `<polygon points="${p}"${on.includes(i) ? ' class="lit"' : ''}/>`).join('')}</svg>`
  return box
}

/** Fills `el` with the time. Digits that changed since last time turn over in the Flip theme. */
export function draw(el, theme, text) {
  if (el.dataset.theme === theme && el.dataset.text === text) return
  const old = el.dataset.theme === theme ? split(el.dataset.text ?? '').main : ''
  el.dataset.theme = theme
  el.dataset.text = text
  const { main, side, first } = split(text)
  const face = make('span', `face ${theme.split(' ')[0].toLowerCase()}`)
  const big = make('span', 'main')
  let small = side ? make('span', 'side', side) : null
  switch (theme) {
    case 'Frost': big.textContent = text; small = null; break
    case 'Bubbles': [...main].forEach((c, i) => { const b = make('span', isDigit(c) ? 'drop' : 'drop tiny', c); b.style.setProperty('--n', i); big.append(b) }); small?.classList.add('drop'); break
    case 'Pixel': big.append(pixels(main)); if (small && [...side].every((c) => PIXELS[c])) small.replaceChildren(pixels(side)); break
    case 'Flip': [...main].forEach((c, i) => big.append(isDigit(c) ? make('span', old && old[i] !== c ? 'card turn' : 'card', c) : make('span', 'dots', c))); break
    case 'Digital': [...main].forEach((c) => big.append(isDigit(c) || c === 'h' ? segments(c) : make('span', c === ':' ? 'dots two' : 'dots'))); break
    default: big.textContent = main; big.dataset.t = main
  }
  face.append(...(small ? first ? [small, big] : [big, small] : [big]))
  el.replaceChildren(face)
}
