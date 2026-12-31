/** The practice die uses a projected icosahedron while tumbling. It shares the
 * screen clock and never contacts the campaign's dice or physics systems. */
const phi = (1 + Math.sqrt(5)) / 2;
type Vec3 = [number, number, number];
const vertices: Vec3[] = [[-1,phi,0],[1,phi,0],[-1,-phi,0],[1,-phi,0],[0,-1,phi],[0,1,phi],[0,-1,-phi],[0,1,-phi],[phi,0,-1],[phi,0,1],[-phi,0,-1],[-phi,0,1]];
const faces: Vec3[] = [[0,11,5],[0,5,1],[0,1,7],[0,7,10],[0,10,11],[1,5,9],[5,11,4],[11,10,2],[10,7,6],[7,1,8],[3,9,4],[3,4,2],[3,2,6],[3,6,8],[3,8,9],[4,9,5],[2,4,11],[6,2,10],[8,6,7],[9,8,1]];
const ns='http://www.w3.org/2000/svg';
const numbers = [20, 2, 13, 7, 10, 5, 12, 17, 3, 15, 14, 8, 19, 1, 11, 18, 6, 16, 9, 4];
const styles = {
  mia:    { dark: [54,14,24],  bright: [217,76,36], edge: '#ffbf76', count: 8 },
  mike:   { dark: [9,22,66],   bright: [40,126,233], edge: '#ffda83', count: 4 },
  maria:  { dark: [6,43,46],   bright: [24,187,144], edge: '#e6f8de', count: 6 },
  neutral:{ dark: [48,32,25],  bright: [172,112,44], edge: '#ffda88', count: 6 },
};
const tau = 2 * Math.PI;
function rotate([x,y,z]: Vec3, [ax,ay,az]: Vec3): Vec3 {
  [x,z] = [x*Math.cos(ay)+z*Math.sin(ay), -x*Math.sin(ay)+z*Math.cos(ay)];
  [y,z] = [y*Math.cos(ax)-z*Math.sin(ax), y*Math.sin(ax)+z*Math.cos(ax)];
  return [x*Math.cos(az)-y*Math.sin(az),x*Math.sin(az)+y*Math.cos(az),z];
}
const normals = faces.map(([a,b,c]): Vec3 => {
  const axis = (i: 0|1|2) => vertices[a]![i] + vertices[b]![i] + vertices[c]![i];
  const x = axis(0), y = axis(1), z = axis(2), length = Math.hypot(x,y,z);
  return [x/length,y/length,z/length];
});
// Face normals land on the camera axis with the first vertex upright.
const orientations = normals.map(([nx,ny,nz],i): Vec3 => {
  const ax = Math.asin(ny), ay = -Math.atan2(nx,nz);
  const [x,y] = rotate(vertices[faces[i]![0]]!, [ax,ay,0]);
  return [ax, ay, -Math.PI/2 - Math.atan2(y,x)];
});
function shape<K extends keyof SVGElementTagNameMap>(tag: K, attrs: Record<string,string|number> = {}) {
  const el = document.createElementNS(ns,tag);
  for (const [k,v] of Object.entries(attrs)) el.setAttribute(k,String(v));
  return el;
}

export class SkillD20 {
  private style = styles.neutral;
  private readonly ring = shape('g');
  private readonly shadow = shape('ellipse',{cx:110,cy:195,ry:6,fill:'black',opacity:0.35});
  private readonly pulse = shape('circle',{cx:110,cy:110,fill:'none','stroke-width':2});
  private readonly group = shape('g',{class:'skill-die-tumble','stroke-linejoin':'round'});
  private readonly tiles = faces.map((_,i) => {
    const group = shape('g'), path = shape('path',{'stroke-width':2.1});
    const inset = shape('polygon',{'stroke-width':1});
    const number = shape('text',{'text-anchor':'middle','dominant-baseline':'central',fill:'#fff7db',
      'font-family':'Georgia,serif','font-weight':'700',stroke:'none'});
    number.textContent = String(numbers[i]!);
    if ([6,9].includes(numbers[i]!)) number.setAttribute('text-decoration','underline');
    group.append(path,inset,number);
    return {group,path,inset,number};
  });
  private resting = -1;
  constructor(svg:SVGElement) {
    svg.setAttribute('viewBox','0 0 220 220');
    this.group.append(...this.tiles.map(tile => tile.group));
    svg.replaceChildren(this.ring,this.shadow,this.pulse,this.group);
    this.setCharacter('');
  }
  setCharacter(id: string) {
    this.style = id === 'mia' || id === 'mike' || id === 'maria' ? styles[id] : styles.neutral;
    const {bright,edge,count} = this.style;
    const jewel = 'rgb('+bright.join(',')+')';
    this.ring.replaceChildren(shape('circle',{cx:110,cy:110,r:98,stroke:edge,fill:jewel,
      'stroke-width':1.4,'stroke-opacity':0.55,'fill-opacity':0.12}));
    this.pulse.setAttribute('stroke',edge);
    this.group.setAttribute('stroke',edge);
    for(let i=0;i<count;i++){
      const mark = shape('g',{transform:'rotate('+(360*i/count)+' 110 110) translate(208 110)',fill:edge});
      if(id==='mia') mark.append(shape('circle',{r:5.3}),shape('circle',{r:2.8,fill:jewel}));
      else if(id==='mike') mark.append(shape('polygon',{points:'-12,0 -3,-3 0,-10 3,-3 12,0 3,3 0,10 -3,3'}));
      else mark.append(shape('polygon',{points:'-8,0 0,-4 8,0 0,4',transform:'rotate(43)'}));
      this.ring.append(mark);
    }
    this.resting = -1;
    this.paint(undefined);
  }
  paint(progress:number|undefined, value = 20) {
    if (progress === undefined && this.resting === value) return;
    this.resting = progress === undefined ? value : -1;
    const t = Math.max(0, Math.min(1, progress ?? 1));
    const u = t<.58 ? t/.58 : t<.84 ? (t-.58)/.26 : (t-.84)/.16;
    const lift = 4*u*(1-u)*(t<.58 ? 33 : t<.84 ? 10 : 2.8);
    const flash = Math.max(0,1-Math.abs(t-.61)*10);
    this.pulse.setAttribute('opacity',String(flash));
    this.pulse.setAttribute('r',String(109-7*flash));
    this.shadow.setAttribute('rx',String(51*(1-lift/80)));
    this.group.setAttribute('transform','translate('+(-18*Math.sin(t*tau)*(1-t))+' '+(-lift)+')');
    const start = orientations[0]!;
    const end = orientations[numbers.indexOf(value)] ?? start;
    const turn = (i: 0|1|2, spins: number) => {
      const travel = ((end[i]-start[i]+tau*2.5)%tau)-Math.PI + spins*tau;
      return start[i]+travel*(1-(1-t)**2.15);
    };
    const angles: Vec3 = [turn(0,2), turn(1,1), turn(2,-1)];
    const pts = vertices.map((v): [number,number] => {
      const [x,y,z] = rotate(v,angles), k = 42.5/(1-z*.095);
      return [110+x*k,110+y*k];
    });
    const {dark,bright} = this.style;
    faces.forEach(([a,b,c],i) => {
      const [p,q,r] = [pts[a]!,pts[b]!,pts[c]!] as const;
      const area = (q[0]-p[0])*(r[1]-p[1])-(q[1]-p[1])*(r[0]-p[0]);
      const {group,path,number,inset} = this.tiles[i]!;
      group.style.display = area < .5 ? 'none' : '';
      path.setAttribute('d','M'+p+'L'+q+'L'+r+'Z');
      if (area < .5) return;
      const [nx,ny,nz] = rotate(normals[i]!,angles);
      const light = Math.max(.05,Math.min(1,.35+(-.45*nx-.75*ny+.25*nz)*.7));
      const rgb = dark.map((x,j)=>Math.round(x+(bright[j]!-x)*light));
      path.setAttribute('fill','rgb('+rgb.join(',')+')');
      const cx=(p[0]+q[0]+r[0])/3, cy=(p[1]+q[1]+r[1])/3;
      const z=Math.max(0,Math.min(1,(nz-.84)/.157)), front=z*z*(3-2*z);
      inset.style.display=front>0?'':'none';
      if(front>0){
        inset.setAttribute('points',[p,q,r].map(([x,y])=>[.88*x+.12*cx,.88*y+.12*cy].join(',')).join(' '));
        inset.setAttribute('fill','rgb('+dark.join(',')+')');
        inset.setAttribute('opacity',String(front*.69));
      }
      number.setAttribute('opacity',String(Math.max(0,Math.min(1,(area-1250)/1550))));
      number.setAttribute('font-size',String(15+19*front));
      const angle=Math.atan2(p[1]-cy,p[0]-cx)*180/Math.PI+90;
      number.setAttribute('transform','translate('+cx+' '+cy+') rotate('+angle+') translate(0 '+(front*3)+')');
    });
  }
}
