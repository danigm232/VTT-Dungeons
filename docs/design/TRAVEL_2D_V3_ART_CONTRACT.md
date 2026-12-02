# Contrato Artístico — Dungeons Travel System 2D V3

- **Fecha:** 2026-12-01
- **Ámbito:** Escenarios 2D de viaje de la Isla de las Tempestades (`P1`, `P2`, `P3`, `R1`) en `prototypes/godot-travel/`.
- **Referentes maestros:** *Octopath Traveler II* (profundidad por planos, atmósfera y luz), *Sea of Stars* (costa, agua, espuma y vitalidad cromática), *Kingdom Two Crowns* (lectura lateral, siluetas y ritmo de viaje), *Eastward* (detalle ambiental narrativo) y *Pillars of Eternity / Divinity* (riqueza pictórica de materiales naturales). **100 % 2D puro** (sin escena 3D ni filtros artificiales de pixelado sobre fotos).

## 1. Coherencia de escala y densidad de detalle con los sprites reales

- **Resolución lógica / captura objetivo:** `1600×900` lógica escalada a `1920×1080` (`16:9`) en Godot Forward+.
- **Referencia de escala (inmutable):** los sprites pintados reales del grupo miden en pantalla:
  - Mía (enana clériga): `~128–132 px` altura visible.
  - Mike (alto elfo mago): `~140–144 px` altura visible.
  - Trinity (mediana pícara): `~116–120 px` altura visible.
- **Implicación estilística crítica:** nuestros personajes poseen sombreado pictórico de alta densidad (`~130 px` de alto con pliegues, reflejos metálicos y rostros detallados). Por tanto, los escenarios **no** usan bloques pixel-art gruesos ni dithering Bayer procedural; usan **ilustración 2D RPG pictórica estilizada de alta resolución**, con pincelada legible, siluetas limpias y densidad de detalle equivalente a los personajes.
- **Filtrado de texturas:**
  - Sprites de personajes/criaturas existentes: `TEXTURE_FILTER_NEAREST` / calibrado según su atlas nativo para preservar nitidez original.
  - Arte ambiental 2D V3 (terreno, acantilados, pinos, nubes, hitos, flora): `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS` sobre recursos nativos de `512–1024 px`, evitando tanto el aliasing escalonado como el desenfoque borroso.

## 2. Dirección de iluminación y jerarquía tonal por plano

- **Luz direccional base:** solar / lunar desde arriba-izquierda (o derecha según fase del día) con borde cálido en aristas superiores y sombras ambientales frías azul-pizarra.
- **Regla de contraste por profundidad (perspectiva atmosférica estricta):**
  1. **Plano 0 — Cielo y astros (`scroll 0.0`):** gradiente atmosférico suave de 3 paradas, sol/luna proporcionado (`r ≈ 0.022`, aspecto corregido), estrellas finas de noche.
  2. **Planos 1A–1C — Nubes multicapa (`scroll 0.04 / 0.09 / 0.16`):** 8 siluetas originales a distintas alturas, escalas, tonos y velocidades suaves; nunca alineadas en fila.
  3. **Plano 2 — Horizonte e islas/farallones remotos (`scroll 0.12–0.22`):** contraste muy bajo (`20–35 %`), saturación reducida, teñidos hacia el color del horizonte por bruma marina.
  4. **Plano 3 — Océano multicapa (`scroll 1.0` con desplazamiento UV parallax):** gradiente de profundidad (azul abisal → cerúleo → turquesa costero), ondas con perspectiva real hacia el horizonte, reflejo solar quebrado, corrientes y espuma de rompiente (cero bloques rectangulares).
  5. **Plano 4 — Acantilados medios y arboleda secundaria (`scroll 0.45–0.65`):** contraste medio (`55–70 %`), veladura atmosférica sutil que despega el plano jugable.
  6. **Plano 5 — Terreno caminable con perfil de altura real + acantilados próximos (`scroll 1.0`):** máximo detalle de material en superficie y cantil (estratos de basalto, raíces, grietas, tierra, musgo, espuma al pie). El perfil `sample_ground_y(world_x)` controla subidas, bajadas, cornisas altas (`P1.3`) y escaleras integradas en la roca (`P1.4`).
  7. **Plano 6 — Personajes, criaturas, bote e hitos interactivos (`scroll 1.0`):** máxima legibilidad cromática y contraste focal (`85–100 %`), pies anclados exactamente a `sample_ground_y(x) + band_y` mediante pivote real de píxeles no transparentes (`botSolidY`), sombra de contacto pegada a la suela y orden `z_index` estricto por `Y` de pies.
  8. **Plano 7 — Primer plano de encuadre (`scroll 1.16–1.25`):** ramas, rocas oscuras, helechos y troncos próximos en los bordes inferiores/laterales (oscurecidos `30–45 %`, sin tapar nunca al grupo) para profundidad cinematográfica tipo *Octopath II* / *Kingdom*.
  9. **Plano 8 — Atmósfera y clima (`CanvasLayer 1`):** rayos crepusculares suaves, bruma de horizonte, lluvia/espuma/esporas y viñeta sutil; modulación unificada por hora y clima sin duplicar fondos.

## 3. Paletas por identidad de tramo (P1 y extensión P2/P3/R1)

- **P1.1 (Retiro y sendero costero):** caliza cálida `#c9b896`, teja terracota `#a6513c`, verde pinar mediterráneo `#496b45`, tierra ocre `#9d7b54`, azul marino luminoso `#2c6a8d`.
- **P1.2 (Cornisa y pinar del viento):** verdes bosque profundos `#294734` / `#3e6141`, musgo `#687c45`, corteza parda `#523b2c`, tierra húmeda `#5d4838`, luz solar filtrada `#f4d99b`.
- **P1.3 (Gran mirador y cresta basáltica — PILOTO):** basalto volcánico gris-azul `#465059` / `#6f7a82`, verde costero azotado por el viento `#4f6b4b`, azul oceánico profundo `#133d5a`, turquesa de rompiente `#2c8c99`, espuma marfil `#edf6f8`.
- **P1.4 (Descenso de 60 m a Pleamar):** basalto húmedo oscuro `#2f3840`, roca musgosa `#3c5749`, turquesa de caverna `#258e91`, toques bioluminiscentes discretos `#6ee7d8` / `#8f7ef0` solo al acercarse a B1.
- **P2 / P3 / R1:** conservan sus paletas canónicas de `TRAVEL_2D_VISUAL_REFERENCES_20261201.md` beneficiándose del cielo, nubes, islas, océano, rocas, flora y perfil de terreno compartidos.

## 4. Pipeline técnico de activos limpios

- Generación de arte ilustrado 2D propio en `output/travel-2d-v3-b2/raw/` sobre fondo croma sólido (`#FF00FF` magenta para flora verde y rocas/nubes; aislamiento limpio sin sombras cortadas).
- Extracción alfa determinista mediante `scripts/process-travel-v3-art.mjs` (flood-fill desde bordes + despill cromático anti-halo + recorte preciso + registro en `SOURCE_MANIFEST.json`).
- Reutilización explícita de recursos existentes del proyecto: sprites de personajes/criaturas (`frames.json`, `characters/imported/`), letreros de dragón (`prototypes/godot-shared/ui/signs/sign_dragon_post.png` y `sign_dragon_plaque.png`), fuentes oficiales `Metamorphous` / `Almendra` y audio ambiental real del repositorio.
