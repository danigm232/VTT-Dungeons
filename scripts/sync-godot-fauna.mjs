import {cp,mkdir,readdir} from 'node:fs/promises';
import path from 'node:path';
const root=path.resolve(import.meta.dirname,'..');
const source=path.join(root,'prototypes/godot-shared/fauna');
for(const project of ['godot-pecio','godot-retiro','godot-campamentos']){
 const target=path.join(root,'prototypes',project,'fauna');
 await mkdir(target,{recursive:true});
 // Solo fuentes: conserva .uid/.import locales de cada proyecto
 for(const file of await readdir(source))if(/\.(gd|gdshader)$/.test(file))await cp(path.join(source,file),path.join(target,file));
}
console.log('Shared gull fauna source synchronized in all 3 Godot projects.');
