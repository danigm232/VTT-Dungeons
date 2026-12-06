import { cp, mkdir, readFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import { source, workspace } from './character-pipeline.mjs';

const scopeFile = 'scopes/rowboat-sprites.candidate.json';
const scope = JSON.parse(await readFile(resolve(source, scopeFile), 'utf8'));
const clips = Object.values(scope.animations);
const sceneProjects = ['prototypes/godot-pecio', 'prototypes/godot-retiro'];
const travelWorktree = process.argv[2];

async function copyResource(project, name) {
  const file = resolve(project, 'characters', name);
  await mkdir(resolve(file, '..'), { recursive: true });
  await cp(resolve(source, name), file, { recursive: true });
}

for (const project of sceneProjects) {
  const root = resolve(workspace, project);
  await copyResource(root, scopeFile);
  for (const clip of clips) {
    await copyResource(root, `definitions/animations/${clip.id}.json`);
    await copyResource(root, `imported/${clip.id}`);
  }
}

if (travelWorktree) {
  const travel = resolve(workspace, travelWorktree, 'prototypes/godot-retiro');
  for (const clip of clips.filter(clip => ['e', 'w'].includes(clip.direction))) {
    await copyResource(travel, `definitions/animations/${clip.id}.json`);
    await copyResource(travel, `imported/${clip.id}`);
  }
}

console.log(`${clips.length} ciclos instalados en Pecio y Retiro${travelWorktree ? ', vistas laterales disponibles para la travesía' : ''}.`);
