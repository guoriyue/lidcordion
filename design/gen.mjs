// draws every direction + state as svg layers, so parts can be swapped in Paper
// run: node design/gen.mjs
import { writeFileSync, mkdirSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const out = join(dirname(fileURLToPath(import.meta.url)), 'assets')
mkdirSync(out, { recursive: true })
const W = 1512, H = 982
const lerp = (a, b, t) => a + (b - a) * t
const f = n => +n.toFixed(1)
const svg = (defs, body) => `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}"><defs>${defs}</defs>${body}</svg>`
const save = (name, s) => writeFileSync(join(out, name + '.svg'), s)
let seed = 7
const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647

// solo preset. low notes sit at the top, like a real one
const WHITE = [['F', 'C'], ['G', 'D'], ['H', 'E'], ['J', 'F'], ['K', 'G'], ['L', 'A'], [';', 'B'], ["'", 'C']]
const BLACK = [['T', 0], ['Y', 1], ['I', 3], ['O', 4], ['P', 5]]   // sits after white n
const CHORDS = [['C', 'F'], ['V', 'C'], ['B', 'G'], ['N', 'Dm'], ['M', 'Am'], [',', 'Em']]

const STATES = {
  start:      { t: 0.28, air: 0,   keys: [],          chord: null },
  playing:    { t: 0.62, air: 0.6, keys: ['H', 'K'],  chord: 'V' },
  compressed: { t: 0.0,  air: 0.4, keys: ['G'],       chord: 'B' },
  open:       { t: 1.0,  air: 0.4, keys: ['L', 'F'],  chord: 'C' },
  puff:       { t: 0.45, air: 1.3, keys: ['J', 'L', 'F'], chord: 'C' },
  map:        { t: 0.4,  air: 0,   keys: [],          chord: null },
  error:      { t: 0.0,  air: 0,   keys: [],          chord: null },
}

// where each pleat sits. opens like a fan, sags a bit at the ends
function fan(t, o) {
  const w = lerp(o.min, o.max, t), a = lerp(0.4, o.fan, t) * Math.PI / 180
  return u => {
    const th = u * 2 * a
    return { x: o.cx + u * w, y: o.cy + (1 - Math.cos(th)) * 2600, th }
  }
}
const at = (p, x, y) => [f(p.x + x * Math.cos(p.th) - y * Math.sin(p.th)), f(p.y + x * Math.sin(p.th) + y * Math.cos(p.th))]
const place = p => `translate(${f(p.x)} ${f(p.y)}) rotate(${f(p.th * 180 / Math.PI)})`
const poly = (pts, fill, extra = '') => `<polygon points="${pts.map(p => p.join(',')).join(' ')}" fill="${fill}" ${extra}/>`

// ---------- A: Castelfidardo ----------
{
  const o = { min: 190, max: 700, fan: 6.5, cx: 690, cy: 500 }
  const defs = `
  <linearGradient id="chrome" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff"/><stop offset=".38" stop-color="#aebcc4"/><stop offset=".5" stop-color="#4c5a64"/><stop offset=".56" stop-color="#dfe8ec"/><stop offset="1" stop-color="#8b99a2"/></linearGradient>
  <linearGradient id="chromeH" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#7d8b94"/><stop offset=".3" stop-color="#fff"/><stop offset=".55" stop-color="#586771"/><stop offset=".7" stop-color="#e6eef1"/><stop offset="1" stop-color="#86949d"/></linearGradient>
  <filter id="pearl" x="0" y="0" width="1" height="1" color-interpolation-filters="sRGB"><feTurbulence type="fractalNoise" baseFrequency=".006 .013" numOctaves="4" seed="11"/><feColorMatrix values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 0 1" result="k"/><feTurbulence type="fractalNoise" baseFrequency=".007 .015" numOctaves="4" seed="11"/><feColorMatrix type="matrix" values=".33 .33 .33 0 0 .33 .33 .33 0 0 .33 .33 .33 0 0 0 0 0 0 1"/><feComponentTransfer><feFuncR type="table" tableValues="0 .01 .04 .12 .62 .85 .2 .05"/><feFuncG type="table" tableValues=".22 .34 .46 .6 .93 .98 .66 .4"/><feFuncB type="table" tableValues=".24 .35 .45 .56 .86 .93 .62 .4"/></feComponentTransfer><feComposite in2="SourceGraphic" operator="in"/></filter>
  <linearGradient id="gloss" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".5"/><stop offset=".3" stop-color="#fff" stop-opacity=".04"/><stop offset=".75" stop-color="#000" stop-opacity=".05"/><stop offset="1" stop-color="#001a1a" stop-opacity=".6"/></linearGradient>
  <linearGradient id="ivory" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#cfc5ae"/><stop offset=".12" stop-color="#fbf6e8"/><stop offset=".9" stop-color="#fffdf5"/><stop offset="1" stop-color="#d8cdb4"/></linearGradient>
  <linearGradient id="lit" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#ff8a1f"/><stop offset=".5" stop-color="#ffc24a"/><stop offset="1" stop-color="#fff0b8"/></linearGradient>
  <linearGradient id="ebony" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#5a5458"/><stop offset=".2" stop-color="#1d181b"/><stop offset="1" stop-color="#050304"/></linearGradient>
  <radialGradient id="btn" cx=".36" cy=".3" r=".8"><stop offset="0" stop-color="#fff"/><stop offset=".55" stop-color="#efe6d2"/><stop offset="1" stop-color="#9d9176"/></radialGradient>
  <radialGradient id="btnLit" cx=".42" cy=".38" r=".7"><stop offset="0" stop-color="#fffbe0"/><stop offset=".5" stop-color="#ffcf5a"/><stop offset="1" stop-color="#f07a10"/></radialGradient>
  <radialGradient id="stone"><stop offset="0" stop-color="#fff"/><stop offset=".5" stop-color="#cdeaf5"/><stop offset="1" stop-color="#5c8090"/></radialGradient>
  <filter id="glow" x="-1.5" y="-1.5" width="4" height="4"><feGaussianBlur stdDeviation="26"/></filter>
  <filter id="soft" x="-.5" y="-.5" width="2" height="2"><feGaussianBlur stdDeviation="46"/></filter>
  <filter id="drop" x="-.3" y="-.3" width="1.6" height="1.7"><feGaussianBlur stdDeviation="30"/></filter>
  <filter id="puff" x="-.5" y="-.5" width="2" height="2"><feGaussianBlur stdDeviation="9"/></filter>`

  // two stacked colour fields with fuzzy edges, rothko style, then the stage lamp
  save('a-bg', svg(defs + `<radialGradient id="lamp" cx=".5" cy="-.05" r="1"><stop offset="0" stop-color="#ffd9a0" stop-opacity=".6"/><stop offset=".45" stop-color="#ff9d5c" stop-opacity=".16"/><stop offset="1" stop-color="#000" stop-opacity="0"/></radialGradient><radialGradient id="vig" cx=".5" cy=".48" r=".75"><stop offset=".5" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#0c0209" stop-opacity=".88"/></radialGradient>`,
    `<rect width="${W}" height="${H}" fill="#35102c"/><rect x="70" y="50" width="1372" height="500" fill="#7a1f3d" filter="url(#soft)"/><rect x="70" y="600" width="1372" height="330" fill="#d0542a" filter="url(#soft)"/><rect width="${W}" height="${H}" fill="url(#lamp)"/><rect width="${W}" height="${H}" fill="url(#vig)"/>`))

  for (const [name, s] of Object.entries(STATES)) {
    const at_u = fan(s.t, o), n = 15, hh = 296, d = lerp(17, 9, s.t)
    let b = `<ellipse cx="756" cy="905" rx="${f(lerp(430, 690, s.t))}" ry="34" fill="#12020a" opacity=".75" filter="url(#drop)"/>`
    if (s.air) b += `<ellipse cx="716" cy="500" rx="${f(lerp(180, 440, s.t))}" ry="330" fill="#ff8d2e" opacity="${f(0.45 * s.air)}" filter="url(#soft)"/>`
    for (let i = 0; i < n; i++) {
      const p0 = at_u(i / n - .5), pm = at_u((i + .5) / n - .5), p1 = at_u((i + 1) / n - .5)
      const v0 = [at(p0, 0, -hh), at(p0, 0, hh)], pk = [at(pm, 0, -hh - d), at(pm, 0, hh + d)], v1 = [at(p1, 0, -hh), at(p1, 0, hh)]
      const open = s.t
      b += poly([v0[0], pk[0], pk[1], v0[1]], `hsl(352 78% ${f(lerp(34, 46, open))}%)`)
      b += poly([pk[0], v1[0], v1[1], pk[1]], `hsl(350 82% ${f(lerp(13, 22, open))}%)`)
      // cream diamonds printed on the lit side of each pleat
      const dia = (size, lit, dark) => {
        const hg = u => Math.max(0, size * (1 - Math.abs(u) / .46)), u0 = i / n - .5, um = u0 + .5 / n, u1 = u0 + 1 / n
        b += poly([at(p0, 0, -hg(u0)), at(pm, 0, -hg(um)), at(pm, 0, hg(um)), at(p0, 0, hg(u0))], lit)
        b += poly([at(pm, 0, -hg(um)), at(p1, 0, -hg(u1)), at(p1, 0, hg(u1)), at(pm, 0, hg(um))], dark)
      }
      dia(206, '#ffe9c4', '#b98a5c'); dia(150, '#12766c', '#0a423e'); dia(70, '#ffe9c4', '#b98a5c')
      b += `<line x1="${pk[0][0]}" y1="${pk[0][1]}" x2="${pk[1][0]}" y2="${pk[1][1]}" stroke="#ff9a8a" stroke-width="1.6" opacity=".7"/>`
      // metal corner guards
      const g = 40
      for (const q of [-1, 1]) {
        b += poly([at(p0, 0, q * hh), at(pm, 0, q * (hh + d)), at(pm, 0, q * (hh + d - g)), at(p0, 0, q * (hh - g * .55))], 'url(#chromeH)')
        b += poly([at(pm, 0, q * (hh + d)), at(p1, 0, q * hh), at(p1, 0, q * (hh - g * .55)), at(pm, 0, q * (hh + d - g))], '#4b5861')
      }
    }
    save(`a-bellows-${name}`, svg(defs, b))

    // bass side
    const box = (x, y, w, h, r) => `<rect x="${x}" y="${y}" width="${w}" height="${h}" rx="${r}" fill="url(#chrome)"/><rect x="${x + 8}" y="${y + 8}" width="${w - 16}" height="${h - 16}" rx="${r - 7}" fill="#fff" filter="url(#pearl)"/><rect x="${x + 8}" y="${y + 8}" width="${w - 16}" height="${h - 16}" rx="${r - 7}" fill="url(#gloss)"/>`
    const stones = (x, y0, y1, n) => Array.from({ length: n }, (_, i) => `<circle cx="${x}" cy="${f(lerp(y0, y1, i / (n - 1)))}" r="5" fill="url(#stone)" stroke="#31444d" stroke-width="1"/>`).join('')
    let l = `<g transform="${place(at_u(-.5))}">${box(-262, -330, 270, 660, 44)}${stones(-20, -278, 278, 24)}`
    l += `<rect x="-232" y="-236" width="186" height="472" rx="30" fill="#0b2b2a" opacity=".82"/><rect x="-232" y="-236" width="186" height="472" rx="30" fill="none" stroke="url(#chrome)" stroke-width="4"/>`
    CHORDS.forEach(([k, c], i) => {
      const x = i < 3 ? -182 : -96, y = -152 + (i % 3) * 132 + (i < 3 ? 0 : 44), on = s.chord === k
      if (on) l += `<circle cx="${x}" cy="${y}" r="84" fill="#ffae2e" filter="url(#glow)"/>`
      l += `<circle cx="${x}" cy="${y + (on ? 1 : 6)}" r="41" fill="#021413" opacity=".8"/><circle cx="${x}" cy="${y}" r="${on ? 37 : 40}" fill="url(#${on ? 'btnLit' : 'btn'})"/>`
      l += `<text x="${x}" y="${y + 4}" text-anchor="middle" font-family="Futura" font-weight="700" font-size="27" fill="#2a0a12">${c}</text><text x="${x}" y="${y + 23}" text-anchor="middle" font-family="Futura" font-weight="500" font-size="15" fill="#5b3a30">${k}</text>`
    })
    save(`a-bass-${name}`, svg(defs, l + '</g>'))

    // treble side
    const kh = 82, ky = -kh * 4
    let r = `<g transform="${place(at_u(.5))}">${box(-8, -368, 372, 736, 40)}`
    r += `<rect x="20" y="-322" width="104" height="644" rx="22" fill="#091a1a"/>`
    for (let i = 0; i < 15; i++) {   // sunray grille
      const y = -292 + i * 41.7, q = Math.abs(i - 7)
      r += `<path d="M30 ${f(y * .3)} L112 ${f(y)}" stroke="url(#chrome)" stroke-width="0"/><polygon points="30,${f(y * .3 - 2)} 112,${f(y - 11 + q * .4)} 112,${f(y + 11 - q * .4)} 30,${f(y * .3 + 2)}" fill="url(#chromeH)"/>`
    }
    r += `<circle cx="30" cy="0" r="34" fill="url(#chrome)"/><circle cx="30" cy="0" r="24" fill="#b01730"/><circle cx="23" cy="-8" r="8" fill="#ff9c9c" opacity=".7"/>`
    r += `<rect x="20" y="-322" width="104" height="644" rx="22" fill="none" stroke="url(#chrome)" stroke-width="5"/><rect x="134" y="${ky - 8}" width="236" height="${kh * 8 + 16}" rx="10" fill="#1a0509"/>`
    WHITE.forEach(([k, note], i) => {
      const on = s.keys.includes(k), y = ky + i * kh
      if (on) r += `<rect x="150" y="${y}" width="240" height="${kh}" fill="#ff9d1f" filter="url(#glow)"/>`
      r += `<rect x="140" y="${y + 2}" width="${on ? 242 : 254}" height="${kh - 4}" rx="9" fill="url(#${on ? 'lit' : 'ivory'})"/>`
      if (!on) r += `<rect x="146" y="${y + kh - 8}" width="244" height="5" rx="2" fill="#9c8f72" opacity=".55"/>`
      r += `<text x="356" y="${y + kh / 2 + 5}" text-anchor="middle" font-family="Futura" font-weight="700" font-size="32" fill="#2a0a12">${k === "'" ? '’' : k}</text><text x="356" y="${y + kh / 2 + 24}" text-anchor="middle" font-family="Futura" font-weight="500" font-size="15" fill="#6a4a3a">${note}</text>`
    })
    BLACK.forEach(([k, i]) => {
      const on = s.keys.includes(k), y = ky + (i + 1) * kh - 25
      r += `<rect x="140" y="${y + 6}" width="150" height="50" rx="8" fill="#000" opacity=".45"/><rect x="140" y="${y}" width="148" height="50" rx="8" fill="url(#${on ? 'lit' : 'ebony'})"/><rect x="146" y="${y + 5}" width="134" height="8" rx="4" fill="#fff" opacity=".22"/><text x="262" y="${y + 33}" text-anchor="middle" font-family="Futura" font-weight="700" font-size="22" fill="#fff">${k}</text>`
    })
    save(`a-treble-${name}`, svg(defs, r + '</g>'))

    if (name === 'puff') {
      let p = ''
      for (let i = 0; i < 70; i++) {
        const u = rnd() - .5, side = rnd() < .62 ? -1 : 1, c = at_u(u), k = rnd()
        const [x, y] = at(c, (rnd() - .5) * 120 * k, side * (hh + 20 + k * 170))
        p += `<circle cx="${x}" cy="${y}" r="${f(lerp(26, 7, k) * (0.6 + rnd() * .8))}" fill="${rnd() < .5 ? '#ffe9cf' : '#ffc48a'}" opacity="${f(lerp(.6, .15, k))}" filter="url(#puff)"/>`
      }
      for (let i = 0; i < 60; i++) {
        const c = at_u(rnd() - .5), side = rnd() < .62 ? -1 : 1, [x, y] = at(c, (rnd() - .5) * 200, side * (hh + 20 + rnd() * 190))
        p += `<circle cx="${x}" cy="${y}" r="${f(1 + rnd() * 3)}" fill="#fff3d6"/>`
      }
      save('a-puff', svg(defs, p))
    }
  }
}

// ---------- B: Pocket ----------
{
  const o = { min: 200, max: 740, fan: 0, cx: 707, cy: 478 }
  const INK = '#1b1a17', hot = { H: '#ff4f9a', K: '#19b5ff', G: '#19b5ff', L: '#ff4f9a', F: '#1fc46a', J: '#19b5ff' }
  const pad = { C: '#ff5a1f', V: '#ff5a1f', B: '#ff5a1f' }
  const T = (x, y, s, size, fill = INK, a = 'middle', w = 800) => `<text x="${x}" y="${y}" text-anchor="${a}" font-family="Avenir Next" font-weight="${w}" font-size="${size}" fill="${fill}">${s}</text>`
  save('b-bg', svg('', `<rect width="${W}" height="${H}" fill="#ffc800"/>`))
  for (const [name, s] of Object.entries(STATES)) {
    const at_u = fan(s.t, { ...o, fan: 0.0001 }), n = 11, hh = 270
    const L = at_u(-.5).x, R = at_u(.5).x, bw = (R - L) / n
    let b = `<rect x="${f(L - 270)}" y="208" width="${f(R - L + 640)}" height="640" rx="46" fill="#d89b00"/>`
    for (let i = 0; i < n; i++) {
      const x = L + i * bw, m = x + bw * .56, y0 = 478 - hh, y1 = 478 + hh, dd = 26
      b += `<polygon points="${f(x)},${y0} ${f(m)},${y0 - dd} ${f(m)},${y1 + dd} ${f(x)},${y1}" fill="#d9ab74"/>`
      b += `<polygon points="${f(m)},${y0 - dd} ${f(x + bw)},${y0} ${f(x + bw)},${y1} ${f(m)},${y1 + dd}" fill="#a97842"/>`
      // corrugated edge peeking out of every fold
      for (let j = 0; j < 22; j++) b += `<circle cx="${f(m)}" cy="${f(y0 - 10 + j * 27)}" r="2.6" fill="#7d5427"/>`
      b += `<rect x="${f(m - 2.5)}" y="${y0 - dd}" width="5" height="${hh * 2 + dd * 2}" fill="#f2cf9f"/>`
      if (i === 5 && s.t > .2) b += ''
    }
    // one printed stripe across the folds
    for (let i = 0; i < n; i++) {
      const x = L + i * bw, m = x + bw * .56
      b += `<polygon points="${f(x)},590 ${f(m)},606 ${f(m)},650 ${f(x)},634" fill="#ff5a1f"/><polygon points="${f(m)},606 ${f(x + bw)},590 ${f(x + bw)},634 ${f(m)},650" fill="#c73c0a"/>`
    }
    save(`b-bellows-${name}`, svg('', b))

    const shell = (x, w, h) => `<rect x="${x}" y="${-h / 2 + 14}" width="${w}" height="${h}" rx="44" fill="#b9b5a8"/><rect x="${x}" y="${-h / 2}" width="${w}" height="${h}" rx="44" fill="#ebe8df"/>`
    let l = `<g transform="translate(${f(L)} 478)">${shell(-272, 284, 640)}`
    // tiny 1-bit screen with a face that squeezes along
    const mood = name === 'error' ? 'x' : s.air ? 'o' : 'u'
    l += `<rect x="-244" y="-290" width="228" height="148" rx="16" fill="${INK}"/><rect x="-232" y="-278" width="204" height="124" rx="6" fill="#c9d3c0"/>`
    const px = (x, y, w, h) => `<rect x="${-232 + x * 6}" y="${-278 + y * 6}" width="${w * 6}" height="${h * 6}" fill="${INK}"/>`
    if (mood === 'x') for (const ex of [9, 21]) l += [0, 1, 2, 3].map(i => px(ex + i, 5 + i, 1, 1) + px(ex + 3 - i, 5 + i, 1, 1)).join('') + px(13, 14, 8, 1)
    else {
      l += px(9, s.air ? 4 : 7, 4, s.air ? 5 : 1) + px(21, s.air ? 4 : 7, 4, s.air ? 5 : 1)
      const mw = Math.round(lerp(6, 20, s.t)); l += px(17 - mw / 2, 12, mw, s.air ? 5 : 1)
      if (s.air) l += Array.from({ length: Math.floor(mw / 2) }, (_, i) => `<rect x="${-232 + (17 - mw / 2 + i * 2 + 1) * 6}" y="${-278 + 13 * 6}" width="6" height="18" fill="#c9d3c0"/>`).join('')
    }
    CHORDS.forEach(([k, c], i) => {
      const x = -244 + (i % 2) * 118, y = -118 + Math.floor(i / 2) * 118, on = s.chord === k
      // fifths go down the left, minors down the right
      const [kk, cc] = CHORDS[(i % 2) * 3 + Math.floor(i / 2)], lit = s.chord === kk
      l += `<rect x="${x}" y="${y + 7}" width="110" height="104" rx="18" fill="#8f8b80"/><rect x="${x}" y="${y + (lit ? 6 : 0)}" width="110" height="104" rx="18" fill="${lit ? pad[kk] || '#ff5a1f' : '#36342f'}"/>`
      l += T(x + 55, y + 58 + (lit ? 6 : 0), cc, 38, '#fff') + T(x + 55, y + 86 + (lit ? 6 : 0), kk, 19, '#fff', 'middle', 600)
    })
    l += `<circle cx="-210" cy="270" r="20" fill="${INK}"/><rect x="-213" y="252" width="6" height="18" rx="3" fill="#ff5a1f"/>` + Array.from({ length: 24 }, (_, i) => `<circle cx="${-160 + (i % 8) * 18}" cy="${254 + Math.floor(i / 8) * 16}" r="4.2" fill="${INK}"/>`).join('')
    save(`b-bass-${name}`, svg('', l + '</g>'))

    const kh = 74, ky = -kh * 4
    let r = `<g transform="translate(${f(R)} 478)">${shell(-12, 382, 640)}<rect x="66" y="${ky - 8}" width="284" height="${kh * 8 + 16}" rx="20" fill="${INK}"/>`
    r += Array.from({ length: 30 }, (_, i) => `<circle cx="${18 + (i % 2) * 20}" cy="${-266 + Math.floor(i / 2) * 38}" r="5.5" fill="${INK}"/>`).join('')
    WHITE.forEach(([k, note], i) => {
      const on = s.keys.includes(k), y = ky + i * kh
      r += `<rect x="74" y="${y + 3}" width="268" height="${kh - 6}" rx="12" fill="${on ? hot[k] : '#fff'}"/>`
      if (!on) r += `<rect x="330" y="${y + 3}" width="12" height="${kh - 6}" rx="6" fill="#cfcbc0"/>`
      r += T(296, y + 40, k === "'" ? '’' : k, 34, on ? '#fff' : INK) + T(296, y + 60, note, 16, on ? '#fff' : '#5d5a52', 'middle', 600)
    })
    BLACK.forEach(([k, i]) => {
      const on = s.keys.includes(k), y = ky + (i + 1) * kh - 23
      r += `<rect x="74" y="${y}" width="164" height="46" rx="12" fill="${on ? '#ff4f9a' : INK}"/>` + T(210, y + 32, k, 24, '#fff')
    })
    save(`b-treble-${name}`, svg('', r + '</g>'))

    if (name === 'puff') {
      // cartoon clouds with ink outlines
      const cloud = (x, y, k, rot) => `<g transform="translate(${x} ${y}) rotate(${rot}) scale(${k})"><path d="M-60 24C-92 24-96-14-64-18-62-52-16-62 0-36 18-60 62-46 58-14 92-10 88 26 58 24Z" fill="#fff" stroke="${INK}" stroke-width="${f(7 / k)}" stroke-linejoin="round"/></g>`
      const m = (L + R) / 2
      let p = cloud(m - 130, 126, 1.15, -14) + cloud(m + 40, 74, .8, 6) + cloud(m + 170, 138, 1.35, 12) + cloud(m - 40, 868, .9, 4) + cloud(m + 130, 900, .6, -8) + cloud(m - 190, 46, .5, -20)
      save('b-puff', svg('', p))
    }
  }
}

// ---------- C: Teatro ----------
{
  // every chord root owns a colour, neighbours on the circle of fifths sit next to each other
  const hue = { C: [18, 96], V: [345, 88], B: [312, 72], N: [262, 70], M: [222, 85], ',': [186, 85] }
  const defs = `<filter id="blur" x="-1" y="-1" width="3" height="3"><feGaussianBlur stdDeviation="40"/></filter><filter id="haze" x="0" y="0" width="1" height="1"><feTurbulence type="fractalNoise" baseFrequency=".0022 .005" numOctaves="4" seed="5"/><feColorMatrix values="0 0 0 0 1  0 0 0 0 .93  0 0 0 0 .85  1.6 0 0 0 -.62"/></filter><filter id="s" x="-.5" y="-.5" width="2" height="2"><feGaussianBlur stdDeviation="10"/></filter>
  <radialGradient id="eye" cx=".4" cy=".35" r=".75"><stop offset="0" stop-color="#fff"/><stop offset=".7" stop-color="#f3ead6"/><stop offset="1" stop-color="#b7a88a"/></radialGradient>
  <linearGradient id="tooth" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#d9caa4"/><stop offset=".25" stop-color="#fffbef"/><stop offset="1" stop-color="#efe3c4"/></linearGradient>
  <linearGradient id="gold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff3b0"/><stop offset=".5" stop-color="#ffc531"/><stop offset="1" stop-color="#d98200"/></linearGradient>`
  save('c-bg', svg('', `<rect width="${W}" height="${H}" fill="#000"/>`))
  for (const [name, s] of Object.entries(STATES)) {
    const [h, sat] = s.chord ? hue[s.chord] : [28, 30], on = s.air > 0
    const w = lerp(330, 1560, s.t), n = 22, x0 = 756 - w / 2, pw = w / n
    let g = '', b = ''
    for (let i = 0; i < n; i++) {
      const u = (i + .5) / n * 2 - 1, fall = Math.exp(-u * u * (on ? 1.5 : 3.4))
      const x = x0 + i * pw, m = x + pw * .5, sag = 26 * (1 - u * u)
      const li = (on ? 60 : 24) * fall + 3, hh = h + u * 26
      g += `<linearGradient id="p${i}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="hsl(${f(hh)} ${sat}% ${f(li * .25)}%)"/><stop offset=".42" stop-color="hsl(${f(hh)} ${sat}% ${f(li)}%)"/><stop offset=".72" stop-color="hsl(${f(hh - 14)} ${sat}% ${f(li * .72)}%)"/><stop offset="1" stop-color="hsl(${f(hh - 24)} ${sat}% ${f(li * .12)}%)"/></linearGradient><linearGradient id="q${i}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="hsl(${f(hh)} ${sat}% ${f(li * .06)}%)"/><stop offset=".45" stop-color="hsl(${f(hh - 8)} ${sat}% ${f(li * .4)}%)"/><stop offset="1" stop-color="hsl(${f(hh - 24)} ${sat}% ${f(li * .04)}%)"/></linearGradient>`
      b += `<polygon points="${f(x)},0 ${f(m)},0 ${f(m)},${f(900 + sag)} ${f(x)},${f(880 + sag)}" fill="url(#p${i})"/><polygon points="${f(m)},0 ${f(x + pw + .6)},0 ${f(x + pw + .6)},${f(880 + sag)} ${f(m)},${f(900 + sag)}" fill="url(#q${i})"/>`
    }
    // one hard lamp from above, plus haze
    b += `<polygon points="690,-20 822,-20 1180,982 332,982" fill="#fff1d8" opacity="${on ? .13 : .16}" filter="url(#s)"/><rect width="${W}" height="${H}" filter="url(#haze)" opacity="${on ? .16 : .22}"/>`
    save(`c-bellows-${name}`, svg(defs + g, b))

    // the face. mismatched eyes, on purpose
    let e = ''
    const spread = lerp(96, 250, s.t), ey = 300
    const eye = (x, rx, ry, px, py, pr) => {
      if (name === 'error') return `<g stroke="#f3ead6" stroke-width="20" stroke-linecap="round"><path d="M${x - 42} ${ey - 42}L${x + 42} ${ey + 42}M${x + 42} ${ey - 42}L${x - 42} ${ey + 42}"/></g>`
      if (!on) return `<path d="M${x - rx} ${ey}Q${x} ${ey + ry * .7} ${x + rx} ${ey}" fill="none" stroke="#f3ead6" stroke-width="15" stroke-linecap="round"/>` + [-.6, 0, .6].map(q => `<path d="M${f(x + q * rx)} ${f(ey + ry * .33 - Math.abs(q) * 14)}l${f(q * 24)} 30" stroke="#f3ead6" stroke-width="9" stroke-linecap="round"/>`).join('')
      return `<ellipse cx="${x}" cy="${ey + 10}" rx="${rx + 8}" ry="${ry + 8}" fill="#000" opacity=".55" filter="url(#s)"/><ellipse cx="${x}" cy="${ey}" rx="${rx}" ry="${ry}" fill="url(#eye)"/><circle cx="${x + px}" cy="${ey + py}" r="${pr}" fill="#080406"/><circle cx="${x + px - pr * .35}" cy="${ey + py - pr * .4}" r="${pr * .26}" fill="#fff"/>`
    }
    const big = s.air > 1 ? 1.22 : 1
    e += eye(756 - spread, 74 * big, 86 * big, 14, 18, 30) + eye(756 + spread, 54 * big, 62 * big, -12, 12, s.air > 1 ? 11 : 20)
    save(`c-eyes-${name}`, svg(defs, e))

    // mouth = the keyboard, teeth = keys. it widens as the lid opens
    const mw = lerp(520, 1000, s.t), tw = (mw - 48) / 8, mx = 756 - mw / 2, my = 492, th = 214
    let m = `<rect x="${f(mx - 14)}" y="${my - 14}" width="${f(mw + 28)}" height="${th + 76}" rx="96" fill="#c2203a"/><rect x="${f(mx)}" y="${my}" width="${f(mw)}" height="${th + 48}" rx="84" fill="#1a0206"/><clipPath id="mouth"><rect x="${f(mx)}" y="${my}" width="${f(mw)}" height="${th + 48}" rx="84"/></clipPath><g clip-path="url(#mouth)">`
    WHITE.forEach(([k, note], i) => {
      const lit = s.keys.includes(k), x = mx + 24 + i * tw, dy = lit ? 26 : 0
      m += `<rect x="${f(x + 2)}" y="${my - 20 + dy}" width="${f(tw - 4)}" height="${th + 14}" rx="18" fill="url(#${lit ? 'gold' : 'tooth'})"/>`
      m += `<text x="${f(x + tw / 2)}" y="${my + th - 44 + dy}" text-anchor="middle" font-family="Didot" font-weight="700" font-size="40" fill="#1a0206">${k === "'" ? '’' : k}</text><text x="${f(x + tw / 2)}" y="${my + th - 20 + dy}" text-anchor="middle" font-family="Avenir Next" font-weight="700" font-size="17" fill="#5c3a20">${note}</text>`
    })
    BLACK.forEach(([k, i]) => {
      const bw = Math.min(tw * .6, 60), x = mx + 24 + (i + 1) * tw - bw / 2
      m += `<rect x="${f(x)}" y="${my - 20}" width="${f(bw)}" height="126" rx="12" fill="#12060a"/><text x="${f(x + bw / 2)}" y="${my + 88}" text-anchor="middle" font-family="Didot" font-weight="700" font-size="26" fill="#fff">${k}</text>`
    })
    save(`c-mouth-${name}`, svg(defs, m + '</g>'))

    // chords are footlights along the lip of the stage
    let q = ''
    CHORDS.forEach(([k, c], i) => {
      const x = 306 + i * 180, lit = s.chord === k, [ch, cs] = hue[k]
      if (lit) q += `<radialGradient id="foot"><stop offset="0" stop-color="hsl(${ch} ${cs}% 66%)" stop-opacity=".95"/><stop offset=".4" stop-color="hsl(${ch} ${cs}% 58%)" stop-opacity=".5"/><stop offset="1" stop-color="hsl(${ch} ${cs}% 50%)" stop-opacity="0"/></radialGradient><ellipse cx="${x}" cy="890" rx="260" ry="210" fill="url(#foot)"/>`
      q += `<path d="M${x - 66} 944A66 66 0 0 1 ${x + 66} 944Z" fill="${lit ? `hsl(${ch} 100% 88%)` : `hsl(${ch} ${cs * .7}% 20%)`}" stroke="hsl(${ch} ${cs}% ${lit ? 80 : 46}%)" stroke-width="4"/><text x="${x}" y="${928}" text-anchor="middle" font-family="Didot" font-weight="700" font-size="36" fill="${lit ? '#1a0206' : '#fff'}">${c}</text><text x="${x}" y="968" text-anchor="middle" font-family="Avenir Next" font-weight="700" font-size="18" fill="#fff">${k}</text>`
    })
    save(`c-lights-${name}`, svg(defs, q))

    if (name === 'puff') {
      // it exhales out of both sides of the mouth
      let p = ''
      for (const side of [-1, 1]) for (let i = 0; i < 46; i++) {
        const k = rnd(), x = 756 + side * (mw / 2 + 10 + k * 330), y = 610 - k * 110 + (rnd() - .5) * (50 + 190 * k)
        p += `<circle cx="${f(x)}" cy="${f(y)}" r="${f(lerp(20, 60, k) * (.5 + rnd() * .7))}" fill="#fff0dc" opacity="${f(lerp(.5, .12, k))}" filter="url(#s)"/>`
      }
      save('c-puff', svg(defs, p))
    }
  }
}

// ---------- finger map overlays (solo) ----------
{
  const rows = [[0, '`1234567890-='], [1.5, 'QWERTYUIOP[]\\'], [1.75, "ASDFGHJKL;'"], [2.25, 'ZXCVBNM,./']]
  const finger = { F: 0, G: 0, T: 0, Y: 0, H: 1, J: 1, I: 1, K: 2, L: 2, O: 2, ';': 3, "'": 3, P: 3 }
  const sharp = { T: 'C♯', Y: 'D♯', I: 'F♯', O: 'G♯', P: 'A♯' }
  const look = {
    a: { veil: '#1a0512', op: .86, font: 'Futura', off: '#4a1c36', offT: '#e8c9b8', col: ['#ffb22e', '#2bb3a2', '#f0647a', '#ffe9c4'], ink: '#2a0a12', chord: '#fff', r: 16 },
    b: { veil: '#ffc800', op: .95, font: 'Avenir Next', off: '#e3ae00', offT: '#4a3a00', col: ['#19b5ff', '#1fc46a', '#ff4f9a', '#ff5a1f'], ink: '#1b1a17', chord: '#1b1a17', r: 22 },
    c: { veil: '#000', op: .84, font: 'Didot', off: '#221c1a', offT: '#b9aa96', col: ['#ff9a3c', '#f25c9c', '#9c7bff', '#4fd0dc'], ink: '#0a0406', chord: '#fffbef', r: 34 },
  }
  for (const [d, k] of Object.entries(look)) {
    const U = 98, ox = 52, oy = 236
    let b = `<rect width="${W}" height="${H}" fill="${k.veil}" opacity="${k.op}"/>`
    const t = (x, y, s, size, fill, w = 700) => `<text x="${f(x)}" y="${f(y)}" text-anchor="middle" font-family="${k.font}" font-weight="${w}" font-size="${size}" fill="${fill}">${s.replace('&', '&amp;')}</text>`
    rows.forEach(([x0, ks], ri) => [...ks].forEach((c, i) => {
      const x = ox + (x0 + i) * U, y = oy + ri * U, note = WHITE.find(w => w[0] === c)?.[1] || sharp[c], ch = CHORDS.find(q => q[0] === c)
      const fill = note ? k.col[finger[c]] : ch ? k.chord : k.off
      const cs = d === 'b' && ch ? '#fff' : k.ink
      b += ch ? `<circle cx="${x + 45}" cy="${y + 45}" r="45" fill="${fill}"/>` : `<rect x="${x}" y="${y}" width="90" height="90" rx="${k.r}" fill="${fill}"/>`
      if (note || ch) b += t(x + 45, y + 48, note || ch[1], 34, cs) + t(x + 45, y + 74, c === "'" ? '’' : c, 19, cs)
      else b += t(x + 45, y + 53, c, 22, k.offT)
    }))
    b += `<rect x="${ox + 4 * U}" y="${oy + 4 * U}" width="${5.5 * U - 8}" height="90" rx="45" fill="none" stroke="${k.chord}" stroke-width="5"/>` + t(ox + 6.7 * U, oy + 4 * U + 55, 'stop the chord', 28, k.chord)
    ;['index', 'middle', 'ring', 'pinky', 'thumb'].forEach((n, i) => {
      const x = 340 + i * 190
      b += `<circle cx="${x}" cy="800" r="16" fill="${[...k.col, k.chord][i]}"/><text x="${x + 28}" y="809" font-family="${k.font}" font-weight="700" font-size="26" fill="${d === 'b' ? k.ink : '#fff'}">${n}</text>`
    })
    save(`${d}-map`, svg('', b))
  }
}

// contact sheet for quick checks in a browser
const parts = { a: ['bellows', 'bass', 'treble'], b: ['bellows', 'bass', 'treble'], c: ['bellows', 'eyes', 'mouth', 'lights'] }
const want = (process.argv[2] || 'start,playing,compressed,open,puff').split(',')
writeFileSync(join(out, 'sheet.html'), `<body style="margin:0;display:grid;grid-template-columns:repeat(${want.length},756px);gap:8px;background:#777">` + Object.entries(parts).flatMap(([d, ps]) => want.map(s => `<div style="position:relative;width:756px;height:491px">${[`${d}-bg`, ...ps.map(p => `${d}-${p}-${s}`), ...(s === 'puff' ? [`${d}-puff`] : [])].map(n => `<img src="${n}.svg" style="position:absolute;inset:0;width:756px">`).join('')}</div>`)).join('') + '</body>')
