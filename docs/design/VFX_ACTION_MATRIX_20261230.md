# Dungeons · Matriz maestra de VFX por acción

**Fecha:** 30/12/2026 *(actualizada el 31/12/2026 con aceptación V3 del usuario)*  
**Ámbito:** Núcleo reutilizable de combate, conjuros, exploración (BG3), entorno táctico y criaturas (`prototypes/godot-shared/combat/` y `godot-table/tactical_performance.gd`), sincronizado con `godot-retiro`, `godot-pecio` y `godot-campamentos`.  
**Motor objetivo:** Godot `4.7.2 Forward+` (Vulkan) · Presupuesto de referencia **NVIDIA GeForce MX350 (2 GB VRAM)**.  
**Dirección artística:** HD-2D / 2.5D (*Octopath Traveler I y II*, *Triangle Strategy*, *Divinity: Original Sin 2*, *Pillars of Eternity I y II*, *Baldur’s Gate 3*) conforme a [`VISUAL_ART_DIRECTION.md`](VISUAL_ART_DIRECTION.md) y `VA-01–VA-18`.

> **Nota de honestidad (V5):** Esta matriz documenta el contrato técnico-artístico y distingue explícitamente entre lo **construido y verificado técnicamente / revisado visualmente** en Godot 4.7.2 Forward+ (`Pass 2 · 30/12/2026`) y las acciones **pendientes de producción, aceptación del usuario o prueba física en mesa/proyector**.

---

## 1. Arquitectura única y presupuesto técnico (MX350)

Todos los mapas 3D y la mesa táctica comparten una **única fuente de verdad** en `prototypes/godot-shared/combat/`:

| Módulo propietario | Responsabilidad | Sincronización |
| --- | --- | --- |
| [`combat_cues.gd`](../../prototypes/godot-shared/combat/combat_cues.gd) | 9 shaders GPU estáticos + primitivas VFX transitorias (`launch`, `_launch_ray_of_frost`, `_impact_ray_of_frost`, `_bolt`, `slash`, `spell_impact`, `ward_dome`, `area`, `ripple`, `sparks`, `flash`, `explore_cue`) | Idéntico en `shared`, `retiro`, `pecio`, `campamentos` |
| [`combat_visuals.gd`](../../prototypes/godot-shared/combat/combat_visuals.gd) | Orquestación de fases (`wind-up → release → flight → contact`), poses, `FogVolume`, charcos de derrota y enlace con `ActionSfx` | Idéntico en `shared`, `retiro`, `pecio`, `campamentos` |
| [`action_sfx.gd`](../../prototypes/godot-shared/combat/action_sfx.gd) | Enrutador polifónico (pool de 6 canales en bus `SFX`), calibración `ASSET_PROFILES` (trim silencio inicial, ganancia dB, `max_dur` con fade-out) y cues procedurales | Idéntico en `shared`, `retiro`, `pecio`, `campamentos` y `godot-table` |
| [`visual_profiles.json`](../../prototypes/godot-shared/combat/visual_profiles.json) | Paleta cromática unificada (`version: 3`, optimizada contra sobreexposición diurna) y perfiles de proyectiles | Idéntico en `shared`, `retiro`, `pecio`, `campamentos` |
| [`body_effects.gdshader`](../../prototypes/godot-shared/characters/body_effects.gdshader) | Shader unificado de 17 condiciones/estados sobre el sprite 2D | Compartido vía `npc_condition_visuals.gd` |

### Reglas técnicas obligatorias para cualquier VFX
1. **Cero lecturas de `SCREEN_TEXTURE` / `DEPTH_TEXTURE`** en VFX transitorios (evita pases de copia en Forward+ sobre MX350).
2. **Mezcla alfa cromática por defecto** (`unshaded, cull_disabled, depth_draw_never, shadows_disabled`): evitar `blend_add` puro con alta opacidad sobre piedra iluminada al mediodía, que quema el color a blanco puro y borra la identidad elemental.
3. **Limpieza determinista:** todo nodo añadido a `CombatCues` debe liberarse automáticamente al finalizar su `Tween` (`0` nodos residuales). En `launch()`, el proyectil debe ocupar **exactamente 1 nodo raíz** bajo `CombatCues` (requisito de `audit_combat_visuals.gd`).
4. **Legibilidad de sprites 2D:** ningún VFX puede tapar de forma opaca la silueta ni el rostro del personaje durante más de `0,25 s`.
5. **Accesibilidad (`reducedMotion`):** conservar siempre el evento de contacto, el *flash* de confirmación y la huella de área; desactivar estelas en vuelo, chispas balísticas, giros y expansiones rápidas.
6. **Sincronización VFX ↔ SFX:** el sonido de lanzamiento suena en `release` (nunca en `t = 0`), el sonido de impacto/bloqueo/curación suena en `contact`, y ningún SFX puede superar `1,65 s` de cola activa ni presentar silencios iniciales `> 0,10 s`.

---

## 2. Catálogo de shaders y primitivas GPU (`combat_cues.gd`)

| Shader / Primitiva | Mezcla | Función visual | Uso principal | `reducedMotion` |
| --- | --- | --- | --- | --- |
| `stroke_shader` | Alfa cromática + núcleo luminoso (`42 %`) | Cintas 3D orientadas a cámara con frente móvil y cola afinada | Haces triples (`ray-of-frost`, `magic-missile`, `fire-bolt`), pilares (`sacred-flame`), espirales (`healing-word`, `channel-life`, `bless`, `feather-fall`, `entangle`, `dip-weapon`), lenguas de fuego | Omitido (conserva `flash`) |
| `slash_arc_shader` | Alfa con borde oscuro (`38 %`) + núcleo candente (`68 %`) | Arcos y estocadas cuerpo a cuerpo con máxima lectura sobre suelo soleado | `slash` (`pierce`, `slash`, `blunt`, `claw`, `sneak`) | Omitido |
| `ward_dome_shader` | Alfa + Fresnel (`pow 1.9`) + retícula romboidal + barrido vertical | Cúpula energética translúcida que preserva 100 % el sprite interior | `shield`, `shield-of-faith`, ataques `blocked` | Omitido (conserva `CombatWard` flash) |
| `fire_cone_shader` | Alfa FBM con bordes orgánicos erosionados (sin triángulo recto) | Huella de rescoldo/chamusquina en el suelo bajo la llamarada | `burning-hands` | Cono orgánico breve (`0,42 s`, sin penachos ni humo) |
| `flame_billboard_shader` | Alfa FBM 2 octavas recortado por silueta orgánica + rampa carmesí→naranja→oro→blanco | Oleada progresiva de 16 penachos 3D de fuego volumétrico + luz `OmniLight3D` + humo | `burning-hands` | Omitido (conserva cono + flash) |
| `frost_beam_shader` | Alfa con vetas cristalinas dentadas + núcleo hielo blanco | Haz glacial direccional con destellos internos y 2 hélices crio | `ray-of-frost` | Omitido (conserva `CombatImpact`) |
| `frost_crystal_shader` | Alfa Fresnel translúcido facetado (zafiro→cian→hielo) | Agujas de hielo voladoras (`6`) y anillo de `8` estalagmitas de hielo emergentes | `ray-of-frost` | Omitido |
| `frost_ground_shader` | Alfa radial 6 puntas dentadas con vetas de escarcha | Costra orgánica de escarcha expandiéndose en el suelo bajo el objetivo | `ray-of-frost` | Omitido |
| `wave_ring_shader` | Alfa + doble banda armónica estrecha + marcas radiales | Anillo radar/sónico nítido sin halo blanco sobreexpuesto | `detect-magic`, `harpy-song`, `light-cantrip`, `thaumaturgy`, `search`, `channel-life`, impactos críticos y ondas de hechizo | Anillo breve (`0,45 s`) o `flash` |
| `sparks()` | Prismas cortos alfa con salida cuadrática | Chispas direccionales o motas ascendentes (`6–14` unidades) | Impactos confirmados, curaciones, brasas, ganzúas | Desactivado |
| `flash()` | `Sprite3D` radial billboard | Confirmación inmediata de contacto/estado (`CombatImpact`, `CombatHealing`, `CombatWard`, `CombatBoon`) | Todas las acciones con contacto | Activo (sin escalado) |

---

## 3. Matriz maestra de VFX y SFX por acción

Leyenda de estado:
- **ACEPTADO (V3)** = Construido, verificado en Godot 4.7.2 Forward+, revisado visualmente con vídeo/comparativa Antes-Después y **aceptado formalmente por el usuario el 31/12/2026**. Pendiente solo de promoción posterior a `godot-table` y prueba física en mesa/proyector.
- **OK (Pass 2)** = Construido, verificado en Godot 4.7.2 Forward+, revisado visualmente en hojas de contacto Pass 2 y calibrado acústicamente (`0` clipping, `0` colas > 3 s). Pendiente de aceptación final del usuario y prueba física en mesa.
- **PARCIAL** = Presente en reglas/animación con cue genérico; requiere arte dedicado en fase posterior.
- **PENDIENTE** = Acción de la aventura aún no producida en `combat_cues.gd`.

### 3.1 Héroes · Armas cuerpo a cuerpo, proyectiles físicos y resultados

| ID acción | Personaje | Hex | VFX Lanzamiento / Vuelo | VFX Contacto / Resultado | `reducedMotion` | SFX Lanzamiento (`release`) | SFX Contacto (`contact`) | Estado |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `dagger` | Trinity / María | `#d8e8f8` | `slash("pierce")` estocada afilada acero (`0,24 s`) | `CombatImpact` + `6` chispas acero | Solo `CombatImpact` | `d8-night-sfx-attack-dagger-slash.ogg` | `pixabay-sword-hit.mp3` | **OK (Pass 2)** |
| `dagger` *(sneak)* | Trinity / María | `#9d3dff` / `#ffbe2e` | `slash("sneak")` doble tajo en X violeta-oro (`0,30 s`) | `CombatImpact` + `10` chispas + `ripple` crítico | Solo `CombatImpact` | `d8-night-sfx-attack-dagger-slash.ogg` | `pixabay-sword-hit.mp3` (`+1,5 dB`, pitch `0,88`) | **OK (Pass 2)** |
| `thrown-dagger` | Trinity / María | `#d8e8f8` | Arco parabólico real + daga 3D con guarda/pomo + disco de motion-blur (`4,2` vueltas) + estela curva (`stroke_shader`, violeta-oro en furtivo) | `slash("pierce"/"sneak")` + `CombatImpact` + `8` chispas | Contacto directo sin vuelo | Procedural `dagger_throw` (silbido ultrarrápido + brillo metálico) | Procedural `weapon_impact_pierce` | **ACEPTADO (V3)** |
| `shortbow` | Trinity / María | `#f2be52` | Arco balístico tangente + flecha 3D con doble emplumado en X + estela curva dorada + destello de suelta | `slash("pierce")` + `CombatImpact` + `8` chispas doradas | Contacto directo sin vuelo | Procedural `bow_release` (cuerda + chasquido + silbido) | Procedural `weapon_impact_pierce` | **ACEPTADO (V3)** |
| `mace` | Mía | `#f0b848` | `slash("blunt")` arco pesado oro + onda suelo `1,3 m` | `CombatImpact` + `6` chispas doradas | Solo `CombatImpact` | `pixabay-sword-swing.mp3` (pitch `0,86`) | `pixabay-sword-hit.mp3` | **OK (Pass 2)** |
| `handaxe` | Mía | `#dce8f5` | `slash("slash")` arco curvo cortante acero (`0,28 s`) | `CombatImpact` + `6` chispas acero | Solo `CombatImpact` | `pixabay-sword-swing.mp3` (pitch `0,86`) | `pixabay-sword-hit.mp3` | **OK (Pass 2)** |
| `thrown-handaxe` | Mía | `#dce8f5` | Arco parabólico real + hacha 3D con pomo/bisel + disco de motion-blur (`3,2` vueltas) + estela curva acero-bronce | `slash("slash")` + `CombatImpact` + `8` chispas acero | Contacto directo sin vuelo | Procedural `axe_throw` (3 ráfagas rotatorias en aire) | Procedural `weapon_impact_heavy` | **ACEPTADO (V3)** |
| `shortsword` | Mike | `#e0ecfa` | `slash("pierce")` estocada acero brillante (`0,24 s`) | `CombatImpact` + `6` chispas acero | Solo `CombatImpact` | `pixabay-sword-swing.mp3` (pitch `1,04`) | `pixabay-sword-hit.mp3` | **OK (Pass 2)** |
| `unarmed` | Todos | `#e8b468` | `slash("blunt")` arco contundente breve + onda | `CombatImpact` + `6` chispas cálidas | Solo `CombatImpact` | `pixabay-sword-swing.mp3` (pitch `1,18`) | `pixabay-sword-hit.mp3` | **OK (Pass 2)** |
| *Fallo (`miss`)* | Todos | `#85a2b5` | Proyectil desviado `+0,48 m` lateral / arco tenue | Pose `dodge` del defensor (sin impacto) | Sin desvío ni esquiva | SFX del arma | Procedural `wind_whoosh` (`-11,5 dB`) | **OK (Pass 2)** |
| *Bloqueo (`blocked`)* | Todos | `#2898ff` | Arma/conjuro detenido en escudo | `ward_dome` Fresnel azul + `CombatWard` | Solo `CombatWard` | SFX del atacante | `d8-night-sfx-combat-blade-parry.ogg` / `magic-ward.ogg` | **OK (Pass 2)** |
| *Arma imbuida (`dip`)* | Todos | `#ff5e18` / `#76e84a` | Tiñe el arco cuerpo a cuerpo a fuego o veneno | `CombatImpact` + chispas | Solo `CombatImpact` | SFX del arma | `pixabay-sword-hit.mp3` | **OK (Pass 2)** |

### 3.2 Héroes · Trucos, conjuros y rasgos de combate

| ID acción | Personaje | Hex | VFX Lanzamiento / Vuelo | VFX Contacto / Área | `reducedMotion` | SFX Lanzamiento (`release`) | SFX Contacto (`contact`) | Estado |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `sacred-flame` | Mía | `#f5a41c` | Pose `spell` (sin proyectil; cae del cielo) | Columna celeste solar (`4,6 m`) + corona 8 cintas oro + sello suelo + `OmniLight3D` solar + `14` motas + pulso `blessed` | Solo `CombatImpact` | Procedural `sacred_flame_cast` | Procedural `sacred_flame_impact` | **ACEPTADO (V3)** |
| `healing-word` | Mía | `#1cd98e` | Pose `spell` | Doble hélice 4 cintas esmeralda-oro + halo coronario + `OmniLight3D` + `ripple` ascendente + `14` motas + pulso `blessed` | Solo `CombatHealing` | Procedural `healing_chime` | Procedural `healing_chime` | **ACEPTADO (V3)** |
| `channel-life` | Mía | `#1cd985` / `#f0b428` | Pose `spell` | 8 cintas divinas oro-esmeralda + halo coronario + `OmniLight3D` + doble `ripple` (`2,6 m`) + `18` motas | Solo `CombatHealing` | Procedural `healing_chime` (`0,88`) | Procedural `healing_chime` (`0,92`) | **ACEPTADO (V3)** |
| `bless` | Mía | `#f2ad1f` | Pose `spell` | 4 cintas doradas ascendentes + halo áureo + `OmniLight3D` + `ripple` ascendente + `12` motas + pulso `blessed` | Solo `CombatBoon` | Procedural `divine_boon` | Procedural `divine_boon` | **ACEPTADO (V3)** |
| `shield-of-faith` | Mía | `#f5b424` | Pose `spell` | `ward_dome` Fresnel oro + 2 anillos orbitales giratorios + `OmniLight3D` + `ripple` + `10` chispas | Solo `CombatWard` | Procedural `ward_shield_holy` | Procedural `ward_shield_holy` | **ACEPTADO (V3)** |
| `ray-of-frost` | Mike | `#1cb8ff` | `_launch_ray_of_frost`: haz glacial dentado (`frost_beam_shader`) + 2 hélices crio + 6 agujas de hielo (`frost_crystal_shader`) + destello en mano + `OmniLight3D` viajera | `_impact_ray_of_frost`: costra de escarcha 6 puntas (`frost_ground_shader`) + anillo de 8 estalagmitas 3D emergentes adaptadas al cuerpo + estrella 6 puntas + 6 volutas de bruma gélida + `OmniLight3D` + 14 esquirlas + pulso `frosted` en el sprite | Solo `CombatImpact` | Procedural `frost_ray_cast` (chorro ártico + barrido cristalino + crujidos de hielo, `0,58 s`) | Procedural `frost_ray_impact` (fractura de cristal + golpe gélido + cascada de 8 esquirlas, `0,74 s`) | **ACEPTADO (V3)** |
| `magic-missile` | Mike | `#9e42ff` | `_launch_magic_missile`: salva de **3 dardos arcanos independientes** en arcos sinuosos + cabezas brillantes + `OmniLight3D` viajera | Triple estallido escalonado violeta-magenta + halo + `OmniLight3D` + `ripple` + `14` chispas | Solo `CombatImpact` | Procedural `magic_missile_cast` (triple zwiip ascendente) | Procedural `magic_missile_impact` (triple estallido) | **ACEPTADO (V3)** |
| `burning-hands` | Mike | `#ff5c14` | Cono orgánico `fire_cone_shader` + **16 penachos volumétricos (`flame_billboard_shader`)** + `OmniLight3D` dinámica + `7` volutas de humo + `20` brasas | Daño en área + `CombatImpact` por objetivo | Cono orgánico `0,42 s` sin penachos | `pixabay-magic-fire.mp3` (`max_dur 1,15 s`) | `pixabay-magic-impact.mp3` | **ACEPTADO (V3)** |
| `shield` | Mike | `#2898ff` | Pose `spell` | `ward_dome` Fresnel zafiro + 2 anillos orbitales giratorios + `OmniLight3D` + `ripple` + `10` chispas | Solo `CombatWard` | Procedural `ward_shield_arcane` | Procedural `ward_shield_arcane` | **ACEPTADO (V3)** |
| `detect-magic` | Mike | `#2e68ff` | Doble pulso radar azul-índigo (`5,4 m`) + halo + `OmniLight3D` + `14` motas | Revelación de auras en zona | Anillo `0,45 s` | Procedural `arcane_pulse` | — | **ACEPTADO (V3)** |
| `steady-aim` | Trinity / María | `#f5b220` | `ripple` foco dorado `1,3 m` + `ExploreAim` flash | Ventaja al siguiente ataque | Solo `flash` | `d8-night-sfx-world-leather-pack.ogg` | — | **OK (Pass 2)** |
| `arcane-recovery` | Mike | `#387eff` | 4 cintas convergentes azul-violeta + halo + `OmniLight3D` + `ripple` ascendente + `12` motas | Recupera espacio de conjuro | Solo `flash` | Procedural `arcane_pulse` (`1,18`) | — | **ACEPTADO (V3)** |

### 3.3 Conjuros y acciones de perfiles secundarios (Aoife, Anteros, Blights, Aldeanos)

| ID acción | Perfil | Hex | VFX Lanzamiento / Vuelo | VFX Contacto / Área | SFX Lanzamiento / Contacto | Estado |
| --- | --- | --- | --- | --- | --- | --- |
| `fire-bolt` | Aoife | `#f05012` | `_bolt` triple haz ígneo (`stroke_shader`) | Estallido 8 puntas fuego + `ripple` + `10` brasas | `pixabay-magic-fire.mp3` / `pixabay-magic-impact.mp3` | **OK (Pass 2)** |
| `radiant-arrows` | Anteros | `#f5aa18` | Proyectil flecha dorada + estela luminosa | Estallido 8 puntas radiante + `ripple` + `10` chispas oro | `d8-night-sfx-magic-reveal.ogg` / `pixabay-magic-impact.mp3` | **OK (Pass 2)** |
| `feather-fall` | Aoife | `#5eb8ff` | Pose `spell_feather` | 3 cintas descendentes de viento azul plata + `ripple` | Procedural `wind_whoosh` / `magic-reveal` | **OK (Pass 2)** |
| `fog-cloud` | Aoife | `#7c94a3` | Pose `spell_fog` | `FogVolume` 18 bancos bitono (pizarra/plata) respirando | `d8-night-sfx-magic-curse.ogg` | **OK (Pass 2)** |
| `entangle` | Blights (`rose-garden`) | `#26a844` | Pose de ataque vegetal | 6 zarcillos esmeralda ascendentes + `ripple` espinoso `1,65 m` | `d8-night-sfx-magic-curse.ogg` / `magic-reveal` | **OK (Pass 2)** |
| `longbow` / `longsword` | Anteros | `#f2be52` / `#e4effa` | Flecha con estela / `slash("slash")` | `CombatImpact` + `6` chispas | `bow_release` / `pixabay-sword-swing.mp3` + `sword-hit.mp3` | **OK (Pass 2)** |
| `thorn-bite` | Blights | `#36b842` | `slash("pierce")` verde espinoso | `CombatImpact` + `6` chispas | `pixabay-creature-growl.mp3` + `sword-hit.mp3` | **OK (Pass 2)** |
| `villager-unarmed*` | Aldeanos | `#e8b468` | `slash("blunt")` breve | `CombatImpact` + `6` chispas | `pixabay-sword-swing.mp3` + `sword-hit.mp3` | **OK (Pass 2)** |
| `identify`, `mending`, `find-familiar`, `floating-disk`, `light-torch` | Aoife | `#7ca6ff` | Pose `spell` + `ripple` genérico | Sin geometría dedicada de familiar/disco | `magic-ritual.ogg` / `magic-arcane.mp3` | **PARCIAL** *(fuera de Stormwreck)* |

### 3.4 Enemigos y criaturas de Stormwreck (Pecio, Retiro, Cuevas de Pleamar)

| ID acción | Criatura | Hex | VFX Lanzamiento / Área | VFX Contacto | SFX Lanzamiento | SFX Contacto | Estado |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `harpy-song` | Arpía (C2/C10) | `#c84ce0` | `wave_ring_shader` ondas armónicas lilas (`2,8 m`) | Condición `hechizada` (`body_effects.gdshader`) | `res://sprites/audio/harpy-song.ogg` (`+13,5 dB`) | — | **OK (Pass 2)** |
| `harpy-claws` / `harpy-multiattack` | Arpía | `#ff4838` | `slash("claw")` **triple arañazo carmesí** | `CombatImpact` + `6` chispas | `pecio/harpy-screech.ogg` | `pixabay-sword-hit.mp3` | **OK (Pass 2)** |
| `harpy-club` | Arpía | `#d69648` | `slash("blunt")` pesado + onda | `CombatImpact` + `6` chispas | `pixabay-sword-swing.mp3` (pitch `0,84`) | `pixabay-sword-hit.mp3` | **OK (Pass 2)** |
| `ghoul-claws` | Gul (C8) | `#6ce028` | `slash("claw")` **triple arañazo verde venenoso** | `CombatImpact` + `6` chispas | `pecio/ghoul-snarl.ogg` (trim `0,32 s`) | `pixabay-sword-hit.mp3` | **OK (Pass 2)** |
| `ghoul-bite` | Gul (C8) | `#72d430` | `slash("pierce")` mordisco verdoso | `CombatImpact` + `6` chispas | `pecio/ghoul-snarl.ogg` (trim `0,32 s`) | `pixabay-sword-hit.mp3` | **OK (Pass 2)** |
| `zombie-bite` | Zombi ahogado | `#7aa668` | `slash("pierce")` mordisco musgo | `CombatImpact` + `6` chispas | `pecio/zombie-bite.ogg` | `pixabay-sword-hit.mp3` | **OK (Pass 2)** |
| `zombie-slam` / `zombie-grapple` | Zombi ahogado | `#709c68` | `slash("blunt")` contundente | `CombatImpact` + `6` chispas | `pecio/zombie-moaning.ogg` | `pixabay-sword-hit.mp3` | **OK (Pass 2)** |
| `octo-tentacle` (+ `rise`/`sweep`/`grip`/`dive`) | Pulpo de esporas (Pleamar B1) | `#1cc8ff` | `slash("blunt")` cian + `CPUParticles3D` (agua y esporas) + onda shader oceánico `b1_impact` + `OmniLight3D` | `CombatImpact` + chispas + deformaciones B1 | `pleamar-octopus/whip.wav` (+ `rise`/`dive`) | `pleamar-octopus/impact.wav` | **OK (Pass 2)** |
| *Aliento eléctrico / ácido / fuego (Dracos / Sparkrender)* | Observatorio / Playa | `#38c8ff` / `#ff6414` | Cono/línea elemental dedicada | Impacto + chispas eléctricas/ígneas | `pixabay-thunder.mp3` / `magic-fire.mp3` | `pixabay-magic-impact.mp3` | **PENDIENTE** *(Entrega Observatorio)* |
| *Esporas micónidas (Alucinación / Pacificación)* | Micónidos (Pleamar) | `#c85cff` / `#52e894` | Nube de esporas bioluminiscentes | Condición `body_effects.gdshader` | `d8-night-sfx-magic-curse.ogg` | — | **PENDIENTE** *(Integrar a `combat_cues.gd`)* |
| *Estirge (Succión) / Kobold alado (Caída de roca)* | Pleamar / Observatorio | `#e84858` / `#c8a878` | Estocada sanguínea / proyectil roca parabólico | `CombatImpact` + `pixabay-stone-impact.mp3` | `pixabay-creature-growl.mp3` / `sword-swing.mp3` | `sword-hit.mp3` / `stone-impact.mp3` | **PENDIENTE** |

### 3.5 Exploración, habilidades de clase (BG3) y entorno táctico

| ID acción | Clase / Uso | Hex | VFX dedicado (`explore_cue` / entorno) | SFX calibrado (`play_basic_or_explore`) | Estado |
| --- | --- | --- | --- | --- | --- |
| `light-cantrip` | Mía | `#f5be28` | Orbe solar flotante + `OmniLight3D` (`7,2 m`) + `ExploreLight` + `ripple` `4,2 m` + `12` motas | Procedural `divine_boon` (`1,24`) | **ACEPTADO (V3)** |
| `guidance` | Mía | `#f2ad1f` | 4 cintas doradas ascendentes + corona áurea + `OmniLight3D` + `ripple` + `12` motas | Procedural `divine_boon` (`1,12`) | **ACEPTADO (V3)** |
| `thaumaturgy` | Mía | `#e87816` | Doble onda sísmica ámbar (`5,4 m` + `4,2 m`) + halo + `OmniLight3D` + `16` motas | Procedural `thaumaturgy_boom` | **ACEPTADO (V3)** |
| `prestidigitation` | Mike | `#2cc4ff` / `#f5b828` | Destello + halo + `22` chispas tricolores (cian/oro/magenta) + `ripple` `2,6 m` | Procedural `arcane_pulse` (`1,32`) | **ACEPTADO (V3)** |
| `mage-hand` | Mike | `#20bfff` | Orbe telequinético + anillo orbital giratorio + 4 filamentos cian-violeta + `OmniLight3D` + `ripple` | Procedural `arcane_pulse` (`1,18`) | **ACEPTADO (V3)** |
| `dip-weapon` | Todos | `#ff5e18` / `#55f240` | 3 espirales elementales ascendentes + `ripple` + `9` brasas/esporas | `pixabay-magic-fire.mp3` (`max_dur 0,85 s`) | **OK (Pass 2)** |
| `search` / `study` | Todos | `#e6a818` | Doble onda radar dorada `4,6 m` (`wave_ring_shader`) | `d8-night-sfx-magic-reveal.ogg` (pitch `1,18`) | **OK (Pass 2)** |
| `pick-lock` / `disarm-trap` | Trinity / María | `#f5be32` | Pose `crouch_work` + `6` chispas metálicas doradas | `d8-night-sfx-world-lock.ogg` | **OK (Pass 2)** |
| `sleight-of-hand` | Trinity / María | `#f5be32` | Pose `interact` + `6` destellos sutiles | `d8-night-sfx-world-leather-pack.ogg` (`+9 dB`) | **OK (Pass 2)** |
| `throw-object` / `throw-oil` | Todos | `#c8b494` / `#ff7a2b` | Proyectil parabólico 3D girando + estela de polvo + onda e impacto en destino (`tactical_environment_core.gd`) | Procedural `axe_throw` (`1,16`) + impactos de superficie | **ACEPTADO (V3)** |
| `throw-ball-bearings` | Todos | `#dce6f2` | Proyectil parabólico + superficie `ball_bearings` | `pixabay-coins.mp3` (trim `0,13 s`, `max_dur 1,05 s`) | **OK (Pass 2)** |
| `torch` | Todos | `#ff9a35` | `OmniLight3D` con parpadeo + `TorchSparks` (`GPUParticles3D`) | `pixabay-magic-fire.mp3` (`max_dur 0,65 s`) | **OK (Pass 2)** |
| `jump` | Todos | `#d4c6a9` | Arco de salto físico (`action_targeting.gd`) | `pixabay-stone-impact.mp3` (trim `0,35 s`, `+13,5 dB`) | **OK (Pass 2)** |

### 3.6 Acciones básicas de combate y condiciones

| ID acción | Hex | VFX dedicado (`explore_cue`) | SFX calibrado (`play_basic_or_explore`) | Estado |
| --- | --- | --- | --- | --- |
| `dash` / `cunning-dash` | `#6ebce8` | `ripple` veloz `1,35 m` + `7` chispas de impulso | `pixabay-running.mp3` (trim `0,42 s`, `max_dur 0,85 s`) | **OK (Pass 2)** |
| `dodge` / `disengage` | `#4eb8f5` | `ripple` ascendente azul-plata `1,25 m` | Procedural `wind_whoosh` | **OK (Pass 2)** |
| `shove` / `grapple` | `#e8a638` | `slash("blunt")` direccional + `7` chispas de polvo | `pixabay-wood-impact.mp3` (trim `0,32 s`, `+7 dB`) | **OK (Pass 2)** |
| `drink-potion` | `#1cd98e` | 3 cintas trenzadas esmeralda + `ripple` + motas | Procedural `potion_gulp` (corcho + sorbo + brillo) | **OK (Pass 2)** |
| `stabilize` / `short-rest` | `#26d98a` / `#f0a828` | Doble onda cálida `2,1 m` + `9` motas ascendentes | `pixabay-magic-heal.mp3` (`+9,5 dB`, `max_dur 1,55 s`) | **OK (Pass 2)** |
| `hide` / `stealth` | `#3a526b` | `ExploreStealth` velo sombrío | `d8-night-sfx-world-leather-pack.ogg` (`+9 dB`) | **OK (Pass 2)** |
| `help`, `influence`, `ready`, `use-object`, `improvise` | `#e8c474` | Pose + `ripple` sutil | `pixabay-page-turn.mp3` / `world-leather-pack.ogg` | **OK (Pass 2)** |
| **17 condiciones D&D 5e** *(envenenada, petrificada, congelada, quemada, necrótica, invisible, paralizada, hechizada, asustada, cegada, ensordecida, aturdida, inconsciente, agotamiento, incapacitada, derribada, oculta)* | Por bit | Shader unificado [`body_effects.gdshader`](../../prototypes/godot-shared/characters/body_effects.gdshader) + overlays `npc_condition_visuals.gd` | Sin cue sonoro dedicado al aplicar/retirar condición | **VFX OK · SFX PENDIENTE** |

---

## 4. Evidencia verificada (30–31/12/2026)

- **Vídeo Pass 2 completo (`39` acciones, `60,20 s`, `1.204` fotogramas, `71` cues SFX sincronizados):** `output/actions-vfx-sfx-audit-20261230/Dungeons_Acciones_VFX_SFX_Final.mp4` (`9,48 MB`, pico bruto `-2,76 dBFS`, `0` muestras recortadas, `0` acciones mudas, `0` acciones `< -18 dB`, `0` colas `> 3 s`).
- **Informe interactivo Antes/Después (SHA-256):** `output/actions-vfx-sfx-audit-20261230/index.html` (`30/30` enlaces verificados, `0` rotos).
- **Manos ardientes V3 (aceptado):** `output/burning-hands-v3-20261230/index.html` + `burning_hands_v3.mp4`.
- **Rayo de escarcha V3 (aceptado 31/12/2026):** `output/ray-of-frost-v3-20261231/index.html` + `ray_of_frost_v3.mp4` (`56` fotogramas `24 FPS`, `remaining_cues=0`, `frost_ray_cast` + `frost_ray_impact`).
- **Showcase V3 Mía, Mike y Trinity (aceptado 31/12/2026):** `output/mia-mike-trinity-v3-20261231/index.html` + `Dungeons_Mia_Mike_Trinity_V3.mp4` (`14` acciones, `592` fotogramas `24 FPS`, `27` eventos SFX, `remaining_cues=0`).
- **Suites Godot 4.7.2 tras el último cambio:** `test_combat_rules.gd` **124/124 PASS** en `godot-retiro`, `godot-pecio` y `godot-campamentos` (`0` errores).

## 5. Protocolo para añadir una acción nueva

1. Registrar su color semántico en `prototypes/godot-shared/combat/visual_profiles.json` (`actionColors`).
2. Asignar primitiva VFX en `combat_cues.gd` reutilizando los 9 shaders compilados (sin añadir `SCREEN_TEXTURE`) y definir su comportamiento en `reducedMotion`.
3. Mapear su SFX de `release` y `contact` (o `play_basic_or_explore`) en `action_sfx.gd`, verificando silencio inicial, volumen dB y `max_dur` en `ASSET_PROFILES`.
4. Sincronizar `prototypes/godot-shared/combat/` hacia `godot-retiro`, `godot-pecio` y `godot-campamentos` **sin modificar archivos `.uid`**.
5. Ejecutar `test_combat_rules.gd`, `test_direct_actions.gd` y una captura Forward+ en el mismo encuadre verificando `0` errores de shader y `0` nodos residuales en `CombatCues`.
