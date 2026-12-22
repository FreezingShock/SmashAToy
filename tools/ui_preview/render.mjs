// node tools/ui_preview/render.mjs <folder from dump.luau> <font folder> [scale]
// Draws the dumped screens in a browser. Fonts are the @fontsource packages of the fonts in Theme.luau,
// unpacked side by side; a missing one falls back to a system font.
import fs from 'node:fs'
import path from 'node:path'
import { createRequire } from 'node:module'
const { chromium } = createRequire(import.meta.url)('playwright')

const [folder, fontFolder, scaleText] = process.argv.slice(2)
const repo = path.resolve(import.meta.dirname, '../..')
const FONTS = { 12187374098: 'monoton', 12187370000: 'bungee-inline', LuckiestGuy: 'luckiest-guy', Bangers: 'bangers',
  FredokaOne: 'fredoka-one', PressStart2P: 'press-start-2p', Nunito: 'nunito' }
const data = (file, type) => `data:${type};base64,${fs.readFileSync(file).toString('base64')}`

let css = '*{box-sizing:border-box;margin:0}body{background:#3a3560;overflow:hidden}div{position:absolute}'
for (const name of new Set(Object.values(FONTS))) {
  const weight = name === 'nunito' ? 700 : 400
  const file = path.join(fontFolder, name, 'files', `${name}-latin-${weight}-normal.woff2`)
  if (fs.existsSync(file)) css += `@font-face{font-family:"${name}";src:url(${data(file, 'font/woff2')})}`
}
const sheets = {}
for (const [base, dir, stem] of [[8000, 'art/icons/sheets', 'icons_'], [9000, 'art/shop/sheets', 'shop_']]) {
  for (let i = 1; fs.existsSync(path.join(repo, dir, `${stem}${i}.png`)); i++) {
    sheets[base + i] = data(path.join(repo, dir, `${stem}${i}.png`), 'image/png')
    css += `.s${base + i}{background-image:url(${sheets[base + i]})}`
  }
}

const rgb = (c, a = 1) => `rgba(${c.join(',')},${a})`
const len = (s, o) => (s === 0 ? `${o}px` : `calc(${s * 100}% + ${o}px)`)
const kid = (node, name) => node.children.find((c) => c.class === name)
const escape = (t) => t.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')

function draw(node, layout) {
  const p = node.props
  if (!Array.isArray(node.children)) node.children = [] // an empty Luau table arrives as {}
  if (node.class === 'PlayerGui' || node.class === 'ScreenGui') {
    if (p.Enabled === false) return ''
    return `<div style="inset:0">${node.children.map((c) => draw(c)).join('')}</div>`
  }
  if (!/^(Frame|Text|Image|Scrolling|Viewport|CanvasGroup)/.test(node.class) || p.Visible === false) return ''
  const s = {}
  const size = p.Size ?? [0, 0, 0, 0]
  const auto = p.AutomaticSize ?? 'None'
  if (layout?.cell) {
    s.width = `${layout.cell[1]}px`; s.height = `${layout.cell[3]}px`
  } else {
    s.width = auto === 'X' || auto === 'XY' ? 'max-content' : len(size[0], size[1])
    s.height = auto === 'Y' || auto === 'XY' ? 'max-content' : len(size[2], size[3])
  }
  if (layout) {
    Object.assign(s, { position: 'relative', order: p.LayoutOrder ?? 0, 'flex-shrink': 0 })
  } else {
    const at = p.Position ?? [0, 0, 0, 0]
    const anchor = p.AnchorPoint ?? [0, 0]
    s.left = len(at[0], at[1]); s.top = len(at[2], at[3])
    if (anchor[0] || anchor[1]) s.transform = `translate(${-anchor[0] * 100}%,${-anchor[1] * 100}%)`
  }
  s['z-index'] = p.ZIndex ?? 1
  const shadows = []
  const gradient = kid(node, 'UIGradient')
  const color = p.BackgroundColor3 ?? [163, 162, 165]
  const clear = 1 - (p.BackgroundTransparency ?? 0)
  if (clear > 0) {
    s['background-color'] = rgb(color, clear)
    if (gradient && !p.Text) {
      s['background-image'] = `linear-gradient(${90 + (gradient.props.Rotation ?? 0)}deg,${gradient.props.Color
        .map(([t, c]) => `${rgb(c.map((v, i) => (v * color[i]) / 255), clear)} ${t * 100}%`).join(',')})`
    }
  }
  const corner = kid(node, 'UICorner')
  if (corner) s['border-radius'] = `${corner.props.CornerRadius[1]}px`
  let stroke = null
  for (const c of node.children) {
    if (c.class === 'UIStroke') {
      if (c.props.ApplyStrokeMode === 'Border') shadows.push(`0 0 0 ${c.props.Thickness}px ${rgb(c.props.Color)}`)
      else stroke = c.props
    } else if (c.class === 'UIShadow' && c.props.Mode !== 'Text') {
      shadows.push(`0 0 ${c.props.BlurRadius[1]}px ${rgb(c.props.Color, 1 - (c.props.Transparency ?? 0))}`)
    } else if (c.class === 'UIPadding') {
      for (const side of ['Left', 'Right', 'Top', 'Bottom']) {
        if (c.props['Padding' + side]) s['padding-' + side.toLowerCase()] = `${c.props['Padding' + side][1]}px`
      }
    } else if (c.class === 'UIScale') s.zoom = c.props.Scale ?? 1
  }
  if (shadows.length) s['box-shadow'] = shadows.join(',')
  if (p.ClipsDescendants || node.class === 'ScrollingFrame') s.overflow = 'hidden'

  let inner = ''
  const image = /(\d+)$/.exec(p.Image ?? '')?.[1]
  let cls = ''
  if (node.class.startsWith('Image') && sheets[image]) {
    const [w, h] = p.ImageRectSize, [x, y] = p.ImageRectOffset
    cls = `s${image}`
    s['background-size'] = `${(1024 / w) * 100}% ${(1024 / h) * 100}%`
    s['background-position'] = `${w === 1024 ? 0 : (x / (1024 - w)) * 100}% ${h === 1024 ? 0 : (y / (1024 - h)) * 100}%`
  }
  if (p.Text) {
    const family = FONTS[/([A-Za-z0-9]+)(\.json)?$/.exec(p.FontFace ?? '')?.[1]] ?? 'sans-serif'
    const px = p.TextSize ?? 14
    const across = { Left: 'flex-start', Right: 'flex-end' }[p.TextXAlignment] ?? 'center'
    const down = { Top: 'flex-start', Bottom: 'flex-end' }[p.TextYAlignment] ?? 'center'
    const t = { 'font-family': `"${family}"`, 'font-size': `${px}px`, 'line-height': 1.1, color: rgb(p.TextColor3 ?? [0, 0, 0]),
      'text-align': (p.TextXAlignment ?? 'Center').toLowerCase(), 'white-space': p.TextWrapped ? 'pre-wrap' : 'pre' }
    if (p.TextTruncate === 'AtEnd') Object.assign(t, { overflow: 'hidden', 'text-overflow': 'ellipsis', 'max-width': '100%' })
    if (stroke) {
      const thick = stroke.StrokeSizingMode === 'ScaledSize' ? stroke.Thickness * px : stroke.Thickness
      Object.assign(t, { '-webkit-text-stroke': `${thick * 2}px ${rgb(stroke.Color)}`, 'paint-order': 'stroke fill' })
    }
    const glow = node.children.filter((c) => c.class === 'UIShadow' && c.props.Mode === 'Text')
      .map((c) => `0 ${c.props.Offset?.[3] ?? 0}px ${c.props.BlurRadius[1]}px ${rgb(c.props.Color)}`)
    if (glow.length) t['text-shadow'] = glow.join(',')
    if (gradient) {
      Object.assign(t, { color: 'transparent', 'background-clip': 'text',
        'background-image': `linear-gradient(${gradient.props.Color.map(([, c]) => rgb(c)).join(',')})`, 'text-shadow': 'none' })
    }
    // the private character Roblox draws as its Robux sign
    const text = (p.RichText ? p.Text : escape(p.Text)).replaceAll('\uE002', '<i class="rbx"></i>')
    Object.assign(s, { display: 'flex', 'justify-content': across, 'align-items': down })
    inner += `<span class="t${p.TextWrapped === false ? '' : ' w'}" data-text="${escape(p.Text).replace(/"/g, '')}" style="${style(t)}">${text}</span>`
  }
  const list = kid(node, 'UIListLayout'), grid = kid(node, 'UIGridLayout')
  let child
  const flow = list ?? grid
  if (flow) {
    const f = flow.props
    const row = grid || f.FillDirection === 'Horizontal'
    const gap = grid ? `${f.CellPadding[3]}px ${f.CellPadding[1]}px` : `${f.Padding?.[1] ?? 0}px`
    const h = { Center: 'center', Right: 'flex-end' }[f.HorizontalAlignment] ?? 'flex-start'
    const v = { Center: 'center', Bottom: 'flex-end' }[f.VerticalAlignment] ?? 'flex-start'
    Object.assign(s, { display: 'flex', 'flex-direction': row ? 'row' : 'column', 'flex-wrap': grid ? 'wrap' : 'nowrap', gap,
      'justify-content': row ? h : v, 'align-items': row ? v : h, 'align-content': 'flex-start' })
    child = { cell: grid && f.CellSize }
  }
  // a box that grows with its words needs those words in the flow
  else if (auto !== 'None' && !p.Text) child = { grow: true }
  inner += node.children.map((c) => draw(c, child)).join('')
  return `<div class="${cls}" data-scroll="${p.CanvasPosition?.[1] ?? 0}" data-name="${escape(p.Name ?? '')}" style="${style(s)}">${inner}</div>`
}
const style = (s) => Object.entries(s).map(([k, v]) => `${k}:${v}`).join(';').replace(/"/g, "'")

css += '.t{position:relative;display:block}.rbx{display:inline-block;width:.78em;height:.78em;margin-right:.12em;border:.17em solid currentColor;border-radius:.2em;transform:rotate(15deg)}'
const browser = await chromium.launch()
for (const file of fs.readdirSync(folder).filter((f) => f.endsWith('.json'))) {
  const screen = JSON.parse(fs.readFileSync(path.join(folder, file), 'utf8'))
  const page = await browser.newPage({ viewport: { width: screen.width, height: screen.height }, deviceScaleFactor: Number(scaleText ?? 1) })
  await page.setContent(`<style>${css}</style>${draw(screen.tree)}`)
  await page.evaluate(() => document.fonts.ready)
  await page.evaluate(() => document.querySelectorAll('[data-scroll]').forEach((d) => (d.scrollTop = Number(d.dataset.scroll))))
  // words that do not fit the box they were given
  const tight = await page.evaluate(() => [...document.querySelectorAll('.t')].flatMap((t) => {
    const a = t.getBoundingClientRect(), b = t.parentElement.getBoundingClientRect()
    const cut = t.scrollWidth > t.clientWidth + 1 || a.width > b.width + 2 || a.height > b.height + 4
    return cut ? [`${t.dataset.text} (${Math.round(Math.max(a.width, t.scrollWidth))}x${Math.round(a.height)} in ${Math.round(b.width)}x${Math.round(b.height)})`] : []
  }))
  await page.screenshot({ path: path.join(folder, file.replace('.json', '.png')) })
  console.log(file.replace('.json', ''), tight.length ? 'does not fit: ' + tight.join('; ') : 'everything fits')
  await page.close()
}
await browser.close()
