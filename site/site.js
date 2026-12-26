import { THEMES, draw } from './themes.js'

const still = matchMedia('(prefers-reduced-motion: reduce)').matches
const clamp = (v) => Math.min(1, Math.max(0, v))

// ---- blur-in text: headings word by word, everything else as one piece ----
for (const h of document.querySelectorAll('h1[data-blur], h2[data-blur]')) {
  const walk = document.createTreeWalker(h, NodeFilter.SHOW_TEXT)
  const texts = []
  while (walk.nextNode()) texts.push(walk.currentNode)
  for (const t of texts) {
    t.replaceWith(...t.data.split(/(\s+)/).filter(Boolean).map((word) => {
      if (!word.trim()) return ' '
      const span = document.createElement('span')
      span.className = 'w'
      span.textContent = word
      return span
    }))
  }
  h.querySelectorAll('.w').forEach((el, i) => el.style.setProperty('--i', i))
}
const seen = new IntersectionObserver((entries) => {
  for (const e of entries) {
    if (!e.isIntersecting) continue
    e.target.classList.add('in')
    seen.unobserve(e.target)
  }
}, { rootMargin: '0px 0px -12% 0px' })
document.querySelectorAll('[data-blur]').forEach((el) => seen.observe(el))

// ---- the real time, the way this device writes it ----
// the glass filter works in pixels, so small clocks need a finer one
const fine = document.querySelector('#wet').cloneNode(true)
fine.id = 'wet-small'
for (const el of fine.children) for (const a of ['dx', 'dy', 'stdDeviation', 'radius']) if (el.hasAttribute(a)) el.setAttribute(a, el.getAttribute(a) * 0.42)
document.querySelector('#wet').after(fine)

const now = document.querySelectorAll('[data-now]')
let theme = THEMES[0]
function refresh() {
  const text = new Date().toLocaleTimeString([], { hour: 'numeric', minute: '2-digit', numberingSystem: 'latn' })
  now.forEach((el) => draw(el, theme, text))
}
refresh()
setInterval(refresh, 1000)

// ---- picking a theme changes every clock on the page that shows the real time ----
const stage = document.querySelector('#stage')
const choices = THEMES.map((name) => {
  const b = document.createElement('button')
  b.type = 'button'
  b.textContent = name
  b.addEventListener('click', () => pick(name))
  return b
})
document.querySelector('.choose').append(...choices)
function pick(name) {
  const changed = name !== theme
  theme = name
  refresh()
  choices.forEach((b) => b.setAttribute('aria-pressed', b.textContent === name))
  stage.setAttribute('aria-label', `The time in the ${name} theme`)
  if (changed && !still) stage.animate([{ opacity: 0, filter: 'blur(18px)', scale: 0.86 }, { opacity: 1, filter: 'blur(0)', scale: 1 }], { duration: 520, easing: 'cubic-bezier(.3, 1.4, .5, 1)' })
}
pick(theme)

// ---- the page has a corner too: same distances as the app ----
const overlay = document.querySelector('#overlay')
let inCorner = false
let shownByButton = 0
const show = () => overlay.classList.toggle('on', inCorner || shownByButton > 0)
addEventListener('pointermove', (e) => {
  if (e.pointerType !== 'mouse') return
  const size = inCorner ? 100 : 90
  inCorner = innerWidth - e.clientX <= size && innerHeight - e.clientY <= size
  show()
})
document.documentElement.addEventListener('pointerleave', () => { inCorner = false; show() })
document.querySelector('#try').addEventListener('click', () => {
  shownByButton++
  show()
  setTimeout(() => { shownByButton--; show() }, 2000)
})

// ---- the drawn screen ----
const demo = document.querySelector('.demo')
const playButton = demo.querySelector('.play')
playButton.addEventListener('click', () => {
  const playing = demo.classList.toggle('playing')
  playButton.setAttribute('aria-label', playing ? 'Pause the animation' : 'Play the animation')
})

// ---- a day: scrolling moves the time from 6 in the morning to just before midnight ----
const section = document.querySelector('.day')
const pin = document.querySelector('.pin')
const clock = document.querySelector('#scrolled')
const formats = [...document.querySelectorAll('.picker button')]
const FIRST = 6 * 60
const LAST = 24 * 60 - 1
// [sky, starts to show, fully there] in minutes
const skies = [['noon', 420, 600], ['dusk', 960, 1110], ['night', 1170, 1320]].map(([name, from, to]) =>
  [document.querySelector(`.${name}`), from, to])
let hour24 = new Intl.DateTimeFormat([], { hour: 'numeric' }).resolvedOptions().hourCycle?.startsWith('h2') ?? false

function drawDay() {
  const way = still ? 0.45 : clamp(-section.getBoundingClientRect().top / (section.offsetHeight - pin.offsetHeight))
  const at = Math.round(FIRST + way * (LAST - FIRST))
  const h = Math.floor(at / 60)
  const m = String(at % 60).padStart(2, '0')
  clock.textContent = hour24 ? `${String(h).padStart(2, '0')}:${m}` : `${h % 12 || 12}:${m} ${h < 12 ? 'AM' : 'PM'}`
  for (const [el, from, to] of skies) el.style.setProperty('--on', clamp((at - from) / (to - from)))
  formats.forEach((b, i) => b.setAttribute('aria-pressed', (i === 1) === hour24))
}
formats.forEach((b, i) => b.addEventListener('click', () => { hour24 = i === 1; drawDay() }))
let queued = false
const queue = () => {
  if (queued) return
  queued = true
  requestAnimationFrame(() => { queued = false; drawDay() })
}
addEventListener('scroll', queue, { passive: true })
addEventListener('resize', queue)
drawDay()
