// Turns Lucide icons into stroke tables for app/gui/icon_data.blood.
// Usage: node scripts/icons.mjs path/to/lucide-react > app/gui/icon_data.blood
// Each stroke is a cubic: x0 y0 x1 y1 x2 y2 x3 y3 on Lucide's 24-unit grid.
import { readFileSync } from "node:fs"
import { join } from "node:path"

const NAMES = [
  "activity", "app-window", "arrow-down", "arrow-left", "arrow-right", "arrow-up", "bot", "check", "chevron-down",
  "clipboard-check", "clock", "copy", "cpu", "disc-3", "file-code-2", "gpu", "hard-drive", "info", "key-round",
  "keyboard", "lock", "memory-stick", "monitor", "monitor-play", "monitor-smartphone", "network", "package", "palette",
  "panel-top", "play", "plus", "power", "refresh-cw", "rotate-ccw", "search-x", "settings", "shield-check",
  "sliders-horizontal", "sparkles", "terminal", "trash-2", "user-round", "users", "wifi", "x", "zap",
]
const dir = join(process.argv[2], "dist/esm/icons")

function arc(x0, y0, rx, ry, deg, large, sweep, x, y) {
  if (!rx || !ry) return [[x0, y0, x0, y0, x, y, x, y]]
  const phi = (deg * Math.PI) / 180, c = Math.cos(phi), s = Math.sin(phi)
  const dx = (x0 - x) / 2, dy = (y0 - y) / 2
  const px = c * dx + s * dy, py = -s * dx + c * dy
  const grow = Math.max(1, Math.sqrt((px / rx) ** 2 + (py / ry) ** 2))
  rx *= grow; ry *= grow
  const den = (rx * py) ** 2 + (ry * px) ** 2
  const k = (large === sweep ? -1 : 1) * Math.sqrt(Math.max(0, (rx * ry) ** 2 - den) / den || 0)
  const qx = (k * rx * py) / ry, qy = (-k * ry * px) / rx
  const cx = c * qx - s * qy + (x0 + x) / 2, cy = s * qx + c * qy + (y0 + y) / 2
  const a0 = Math.atan2((py - qy) / ry, (px - qx) / rx)
  let da = Math.atan2((-py - qy) / ry, (-px - qx) / rx) - a0
  if (sweep && da < 0) da += 2 * Math.PI
  if (!sweep && da > 0) da -= 2 * Math.PI
  const n = Math.max(1, Math.ceil(Math.abs(da) / (Math.PI / 2) - 1e-6)), t = (4 / 3) * Math.tan(da / n / 4)
  const at = (u, v) => [cx + rx * u * c - ry * v * s, cy + rx * u * s + ry * v * c]
  return Array.from({ length: n }, (_, i) => {
    const a = a0 + (da * i) / n, b = a0 + (da * (i + 1)) / n
    return [
      ...at(Math.cos(a), Math.sin(a)), ...at(Math.cos(a) - t * Math.sin(a), Math.sin(a) + t * Math.cos(a)),
      ...at(Math.cos(b) + t * Math.sin(b), Math.sin(b) - t * Math.cos(b)), ...at(Math.cos(b), Math.sin(b)),
    ]
  })
}

function path(d) {
  const out = []
  let i = 0, x = 0, y = 0, sx = 0, sy = 0, cmd = "", hx = 0, hy = 0
  const skip = () => { while (/[\s,]/.test(d[i] ?? "")) i++ }
  const num = () => { skip(); const m = /^[+-]?(\d+\.?\d*|\.\d+)(e[+-]?\d+)?/i.exec(d.slice(i)); i += m[0].length; return +m[0] }
  const flag = () => { skip(); return d[i++] === "1" }
  const line = (a, b) => { out.push([x, y, x, y, a, b, a, b]); x = a; y = b }
  for (skip(); i < d.length; skip()) {
    if (/[a-z]/i.test(d[i])) cmd = d[i++]
    const rel = cmd === cmd.toLowerCase(), ox = rel ? x : 0, oy = rel ? y : 0
    const was = cmd.toUpperCase()
    if (was === "Z") { line(sx, sy); cmd = ""; continue }
    if (was === "M") { x = ox + num(); y = oy + num(); sx = x; sy = y; cmd = rel ? "l" : "L" }
    else if (was === "L") line(ox + num(), oy + num())
    else if (was === "H") line(ox + num(), y)
    else if (was === "V") line(x, oy + num())
    else if (was === "A") {
      const [rx, ry, deg] = [num(), num(), num()], large = flag(), sweep = flag(), a = ox + num(), b = oy + num()
      out.push(...arc(x, y, rx, ry, deg, large, sweep, a, b)); x = a; y = b
    } else if (was === "C" || was === "S") {
      const [ax, ay] = was === "C" ? [ox + num(), oy + num()] : [2 * x - hx, 2 * y - hy]
      const bx = ox + num(), by = oy + num(), a = ox + num(), b = oy + num()
      out.push([x, y, ax, ay, bx, by, a, b]); hx = bx; hy = by; x = a; y = b
      continue
    } else throw new Error(`Unsupported path command ${cmd} in ${d}`)
    hx = x; hy = y
  }
  return out
}

function shape([tag, a]) {
  const n = (k) => +(a[k] ?? 0)
  if (tag === "path") return path(a.d)
  if (tag === "line") return path(`M${a.x1} ${a.y1}L${a.x2} ${a.y2}`)
  if (tag === "circle") return path(`M${n("cx") - n("r")} ${a.cy}a${a.r} ${a.r} 0 1 0 ${2 * n("r")} 0a${a.r} ${a.r} 0 1 0 ${-2 * n("r")} 0`)
  if (tag === "rect") {
    const [x, y, w, h] = [n("x"), n("y"), n("width"), n("height")], r = +(a.rx ?? a.ry ?? 0)
    return path(`M${x + r} ${y}h${w - 2 * r}a${r} ${r} 0 0 1 ${r} ${r}v${h - 2 * r}a${r} ${r} 0 0 1 ${-r} ${r}h${2 * r - w}a${r} ${r} 0 0 1 ${-r} ${-r}v${2 * r - h}a${r} ${r} 0 0 1 ${r} ${-r}`)
  }
  if (tag === "polyline" || tag === "polygon") return path(`M${a.points}${tag === "polygon" ? "z" : ""}`)
  throw new Error(`Unsupported shape ${tag}`)
}

const fmt = (v) => { const t = v.toFixed(2).replace(/0+$/, "").replace(/-0\.$/, "0."); return t.endsWith(".") ? `${t}0` : t }
const variant = (name) => name.split("-").map((p) => p[0].toUpperCase() + p.slice(1)).join("")
let arms = "", tables = ""
for (const name of NAMES) {
  let source = readFileSync(join(dir, `${name}.mjs`), "utf8")
  const alias = /export \{ default \} from ['"]\.\/(.+?)['"]|from ['"]\.\/([\w-]+\.mjs)['"]/.exec(source)
  if (alias && !source.includes("__iconData = {")) source = readFileSync(join(dir, alias[1] ?? alias[2]), "utf8")
  const nodes = new Function(`return ${/__iconData = (\{[\s\S]*?\n\});/.exec(source)[1]}`)().node
  const strokes = nodes.flatMap(shape).filter((s) => Math.hypot(s[6] - s[0], s[7] - s[1]) > 1e-3 || Math.hypot(s[2] - s[0], s[3] - s[1]) > 1e-3)
  const dots = nodes.flatMap(shape).length - strokes.length
  if (dots > 0 && process.env.DEBUG) console.error(name, "dropped", dots)
  const id = name.replaceAll("-", "_").toUpperCase()
  tables += `priv const ${id}: [f32; ${strokes.length * 8}] = [${strokes.flat().map(fmt).join(", ")}]\n`
  arms += `        .${variant(name)} => paint_strokes(mut c, ${id}, size, st)\n`
}
console.log(`/// Generated by scripts/icons.mjs from Lucide (ISC licence). Do not edit by hand.
namespace ws.gui

@derive(Copy, Eq, Show)
pub enum Icon { ${NAMES.map(variant).join(", ")} }

${tables}
fn paint_icon(mut c: ui.canvas.Ctx, icon: Icon, size: f32, st: ui.canvas.StrokeStyle) {
    match icon {
${arms}    }
}`)
