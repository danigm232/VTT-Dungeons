import { existsSync, readFileSync, readdirSync } from 'node:fs'
import { join, resolve } from 'node:path'
import { spawn, spawnSync } from 'node:child_process'
import { networkInterfaces } from 'node:os'
import { once } from 'node:events'

process.chdir(resolve(import.meta.dirname, '..'))
const project = resolve('runtime/godot-table')
const env = process.env
env.DUNGEONS_COMBAT_LAB = '1'
env.DUNGEONS_TABLE_PORT = '48967'
const packages = join(env.LOCALAPPDATA || join(env.USERPROFILE,'AppData','Local'), 'Microsoft','WinGet','Packages')
const roots = [join(env.ProgramFiles,'Godot'),join(env.LOCALAPPDATA || '', 'Programs','Godot')]
if (existsSync(packages)) {
  for (const dir of readdirSync(packages)) if (dir.startsWith('GodotEngine.GodotEngine_')) roots.push(join(packages,dir))
}
const exe = 'Godot_v4.7.2-stable_win64.exe'
const engine = roots.map(root => join(root,exe)).find(existsSync) || 'godot.exe'
function run(bin,args) {
  const result = spawnSync(bin,args,{stdio:'inherit',windowsHide:true})
  if (result.error) throw result.error
  if (result.status !== 0) throw Error('Fallo al preparar el juego con ' + bin)
}
const config = () => JSON.parse(readFileSync(join(project,'table/network.json'),'utf8'))
const cached = existsSync(join(project,'.godot/global_script_class_cache.cfg'))
let prepared = false
try {
  const {port,address} = config()
  prepared = cached && port === Number(env.DUNGEONS_TABLE_PORT) &&
    Object.values(networkInterfaces()).flat().some(item => item.address === address) &&
    existsSync(join(project,'table/combat_lab.gd'))
} catch {}
if (!prepared || !process.argv.includes('--prepared')) {
  run(process.execPath,['scripts/build-godot-table.mjs'])
  const manifest = join(project,'.table-import-manifest.json')
  const stamp = join(project,'.godot/table-imported.txt')
  const {createHash} = await import('node:crypto')
  const signature = createHash('sha256').update(readFileSync(manifest)).digest('hex')
  if (!cached || !existsSync(stamp) || readFileSync(stamp,'utf8').trim() !== signature) {
    run(engine,['--headless','--path',project,'--editor','--import'])
    const {writeFileSync} = await import('node:fs')
    writeFileSync(stamp,signature)
  }
}
let relay
try {
  const args = ['--path',project]
  if (config().address !== '127.0.0.1') {
    relay = spawn(process.execPath,['scripts/godot-table-relay.mjs',project],{stdio:['ignore','pipe','inherit'],windowsHide:true})
    const ready = await new Promise(resolve => {
      const timeout = setTimeout(()=>resolve(false),5000)
      function done(ok) {clearTimeout(timeout); resolve(ok)}
      relay.stdout.once('data',data=>{process.stdout.write(data);done(data.toString().startsWith('Mando Stormwreck:'))})
      relay.once('exit',()=>done(false))
      relay.once('error',()=>done(false))
    })
    if (!ready) {
      relay.kill()
      console.warn('Se abre el combate local sin mando movil.')
      args.push('--','--table-local-only')
    }
  }
  const game = spawn(engine,args,{stdio:'inherit'})
  const [code] = await once(game,'exit')
  process.exitCode = code ?? 1
} finally {
  if (relay && relay.exitCode === null) relay.kill()
}
