// Original pixel scenery at postcard scale. Each place has a static print
// plus a few moving details. The character uses the app's original sprites.
function paintScene(canvas,place,time=0) {
  const c=canvas.getContext('2d')
  const rect=(x,y,w,h,color)=>{c.fillStyle=color;c.fillRect(Math.round(x),Math.round(y),w,h)}
  function orb(x,y,r,color) {
    for(let i=-r;i<=r;i++){
      const z=Math.floor(Math.sqrt(r*r-i*i))
      rect(x-z,y+i,z*2+1,1,color)
    }
  }
  const line=(x,y,dx,dy,n,color,size=1)=>{
    for(let i=0;i<n;i++)rect(x+dx*i,y+dy*i,size,size,color)
  }
  let seed=1763
  function rand(n){seed=seed*16807%2147483647;return Math.floor(n*seed/2147483647)}
  const night=place===3, bloom=place===2, forest=place===1, bay=!place
  const sky=[['#65c2e6','#85d9eb','#a1e4ee','#bfedef','#e1f5ea'],['#8bcad1','#a5ddd3','#c1e9d0','#e0f0c7','#fff4cb'],
    ['#eea2a4','#ffb5aa','#ffc6ad','#ffdfb8','#ffedbd'],['#273260','#384781','#495ba1','#7178b5','#9d99cf']][place]
  const ink=night?'#262a52':'#50334a',white=night?'#dcf3ff':'#fff9df',red='#d44b44'
  for(let i=0;i<5;i++)rect(0,18*i,256,19,sky[i])
  if(night) {
    for(let x=0;x<256;x++) {
      const y=22+Math.sin(x/29)*9+Math.sin(x/14)*3
      rect(x,y,1,11+(x%5),'#61d1cf33')
      rect(x,y+9,1,9,'#67e3c45e')
      rect(x,y+16,1,3,'#a7f5db8f')
    }
    for(let i=0;i<72;i++){
      const x=rand(256),y=rand(70)
      rect(x,y,1,1,white)
      if((i+Math.floor(time/6))%9===0){rect(x-1,y,3,1,white);rect(x,y-1,1,3,white)}
    }
    for(let y=-12;y<=12;y++)for(let x=-12;x<=12;x++){
      if(x*x+y*y<=144 && (x-5)**2+(y+4)**2>100)rect(153+x,32+y,1,1,white)
    }
  } else {
    orb(152,38,16,'#fff4bd80');orb(152,38,13,'#fffac7')
    for(const [base,y,r] of [[15,34,6],[92,20,8],[190,48,6],[239,28,9],[70,60,4],[134,53,4]]){
      const x=(base+Math.floor(time/13)+50)%356-50
      for(const [j,k,s] of [[-2,0,.65],[-1,-.45,1],[0,-.87,1.3],[1,-.5,.84],[2,0,.52]])
        orb(x+j*r,Math.floor(y+k*r),Math.ceil(r*s),white)
      rect(x-3*r,y,6*r+2,4,white);rect(x-r*2,y+4,r*5,2,'#ffeccb');rect(x+3*r+4,y+1,6,2,white)
    }
  }
  if(!bay) {
    for(let layer=0;layer<2;layer++){
      const color=(night?['#697fb3','#405d90']:bloom?['#d7909c','#ad7689']:['#97c8ad','#70a99b'])[layer]
      for(let x=0;x<256;x++){
        const h=80-Math.abs(Math.cos((x+layer*48)/38))*(24-layer*8)+rand(3)
        rect(x,h,1,60,color)
      }
    }
  }
  function peak(x,y,h) {
    for(let i=0;i<h;i++){
      const dx=Math.floor(i*1.1)
      rect(x-dx,y+i,dx*2+1,1,night?'#9ab2db':'#a682a0')
      rect(x+Math.floor(i/6),y+i,Math.ceil(i*.94),1,night?'#586999':'#886b90')
    }
    for(let i=-16;i<=16;i++)rect(x+i,y+Math.abs(i)*.94,1,Math.floor((17-Math.abs(i))*.45)+rand(4),white)
  }
  if(night){peak(44,28,67);peak(91,51,49);peak(11,47,55)}
  if(bloom)peak(103,38,54)
  if(bay||bloom){
    for(const [x,w] of [[3,32],[107,19],[237,28]]){
      for(let i=-w;i<=w;i++)rect(x+i,82,1,-Math.round((w-Math.abs(i))*.41+rand(3)),bloom?'#ae627b':'#71b6b7')
    }
    const water=bay?['#459fbe','#45b8c3','#52ceca','#76ded3']:['#9a809f','#c9909a','#e69c91','#f8bd91']
    for(let j=0;j<4;j++)rect(0,81+j*10,256,11,water[j])
    rect(0,81,256,1,white)
    for(let i=0;i<175;i++){
      const x=rand(256), y=83+rand(36),w=rand(12)+1
      rect(x+Math.sin(time/7+i)*3,y,w,1,Math.abs(x-152)<(y-75)*.74?'#ffedaa':i%3?'#ffffff95':'#644b8238')
    }
  }
  function pine(x,y,h,tint,snow=false) {
    rect(x-1,y-h,3,h,'#674456')
    for(let j=0;j<3;j++){
      const top=y-h+j*h*.19, rows=Math.ceil(h*(.35+j*.04))
      for(let i=0;i<rows;i++){
        const a=Math.floor(i*.63)
        rect(x-a,top+i,2*a+1,2,tint[0])
        rect(x-a,top+i,a+1,1,tint[1])
        if(snow && i<rows*.7)rect(x-a,top+i,2*a+1,1,i%5===4?'#bedcee':white)
      }
    }
  }
  function bushes(x,y,r,shade,light,high) {
    orb(x,y,r,shade);orb(x-2,y-3,r-2,light)
    for(let i=0;i<r*2;i++){
      const a=rand(2*r)-r
      rect(x+a,y-Math.sqrt(r*r-a*a)+rand(Math.ceil(r*.7)),rand(4)+1,2,i%2?light:high)
    }
  }
  if(bay){
    // A small sailboat and the keeper's cottage sit on opposite shores.
    const sx=51+Math.round(9*Math.sin(time/45))
    for(let y=0;y<14;y++)rect(sx-Math.floor(y*.6),72+y,Math.ceil(y*.6),1,white)
    rect(sx+1,76,1,12,ink);rect(sx-9,87,19,2,ink);rect(sx-7,89,14,2,red)
    for(let i=0;i<138;i++){
      const h=Math.floor(7+Math.sin(i*.3)*2+Math.sin(i*.07)*4+Math.min(16,i*.25))
      rect(i+138,102,1,-h,'#605573')
      rect(i+138,100,1,-h+1,i%17<6?'#946577':'#b88371')
      rect(i+138,101-h,1,4,'#629057')
      rect(i+138,98-h,1,3,'#b6cc61')
    }
    rect(139,102,107,2,white);rect(151,105,49,1,white)
    for(let i=0;i<46;i++){
      const d=Math.floor(i/13)
      rect(195-d,34+i,17+2*d,1,ink)
      rect(197-d,34+i,13+2*d,1,i%22<11?white:red)
      rect(206+d,34+i,4+d,1,i%22<11?'#f0b591':'#aa3944')
    }
    rect(191,32,25,4,ink);rect(197,20,13,13,ink);rect(199,22,9,9,'#ffb941')
    rect(200,22,3,8,'#fff5a8');rect(203,22,1,9,ink)
    for(let i=0;i<8;i++){rect(202-i,13+i,3+2*i,1,ink);if(i>1)rect(203-i,14+i,2*i,1,red)}
    rect(203,9,1,6,ink);rect(203,9,7,3,red)
    for(let i=191;i<=215;i+=6)rect(i,28,1,5,ink)
    rect(191,28,25,1,ink);rect(202,40,3,5,ink);rect(202,61,3,5,ink)
    rect(166,67,24,15,ink);rect(168,67,20,14,white);rect(171,72,4,9,'#486478');rect(181,71,4,5,'#76a9bc')
    for(let i=0;i<9;i++)rect(171-i,59+i,14+i*2,2,i%4===0?'#a74c46':red)
    for(let i=0;i<5;i++)bushes(219+i*9,76,7+rand(5),'#398779','#80b854','#ced75c')
    for(const [x,y] of [[120,39],[137,45],[111,50]]){
      const rise=Math.sin(time/3+x)>0?-.5:.25
      line(x+Math.sin(time/22)*4,y,1,rise,5,ink)
      line(x+Math.sin(time/22)*4,y,-1,rise,5,ink)
    }
  }
  if(night||forest) {
    const back=night?['#324974','#58749e']:['#336f6c','#478f70']
    for(let x=0;x<268;x+=10)pine(x,102+rand(6),26+rand(35),back,night)
    rect(0,95,256,35,night?'#c7def8':'#8fbd61')
    if(forest) {
      rect(155,64,65,37,ink);rect(157,64,61,35,'#b95c3e')
      for(let j=0;j<7;j++)rect(157,66+j*5,61,2,'#dc8150')
      rect(198,32,9,23,ink);rect(200,32,6,23,'#ab654e')
      for(let i=0;i<4;i++)orb(202-i*3+Math.sin(time/8+i)*2,29-i*6,2+i,'#fff9ddaf')
      for(let j=0;j<32;j++){
        rect(173-j*.85,35+j,29+Math.ceil(j*1.7),2,ink)
        if(j>1)rect(175-j*.85,35+j,25+Math.ceil(j*1.7),1,j%5===0?'#ab3836':'#ec6740')
      }
      rect(165,75,13,24,ink);rect(167,77,9,22,'#84474a');rect(173,88,2,2,'#ffd968')
      rect(191,73,18,15,ink);rect(193,75,14,11,'#ffdd6e')
      rect(199,75,2,12,ink);rect(193,79,15,2,ink)
      for(let i=0;i<6;i++)bushes(215+i*10,99,8+rand(5),'#286e58','#64a74a','#aed757')
    }else{
      orb(190,65,27,ink);orb(190,65,25,'#b3bee4');orb(193,64,20,'#6772a7')
      rect(184,38,8,28,ink);line(189,58,1,-1,25,ink,9);line(191,60,1,-1,25,'#88bfd2',5)
      line(208,34,1,1,9,ink,5);line(211,33,1,1,8,'#aabedc',3)
      rect(159,65,62,34,ink);rect(162,69,56,29,'#686798')
      for(let x=167;x<220;x+=11)rect(x,77,5,10,'#ffcf6b')
      rect(158,64,64,4,white);rect(150,94,90,8,white)
    }
    for(const x of [250,237,12,31,42,3])pine(x,112,50+rand(51),night?['#293056','#405888']:['#1a5548','#2d7960'],night)
  }
  if(bloom){
    for(let i=0;i<4;i++){
      const y=24+i*14, half=10+i*4
      rect(183-half,y+4,2*half,13,ink);rect(184-half,y+7,2*half-2,9,'#d65143')
      for(let x=187-half;x<181+half;x+=6)rect(x,y+9,3,6,'#ffe3a0')
      for(let x=-half-6;x<=half+6;x++){
        const curve=Math.floor(8*Math.sin(Math.abs(x)/(half+6)*2.3))
        rect(183+x,y+curve-2,1,4,'#4a3357')
      }
    }
    rect(183,10,1,15,ink);rect(181,14,5,2,ink)
    for(let i=0;i<12;i++)bushes(157+i*10,79,7+rand(8),'#a54162','#ec7493','#ffadad')
    for(let x=113;x<256;x++){
      const y=99-Math.sin((x-113)/135*Math.PI)*11
      rect(x,y,1,4,ink);rect(x,y-7,1,2,'#aa293b')
      if(x%11===0)rect(x,y-9,2,11,'#aa293b')
    }
    for(let x=0;x<12;x++)bushes(x*7-7,77,7+rand(9),'#8a3462','#e3657b','#ffacac')
    line(8,108,.19,-1,86,ink,10);line(18,61,1,-.57,60,ink,5)
    for(let x=-6;x<88;x+=10)bushes(x,9+rand(18),14+rand(11),'#b54364','#ed7496','#ffafaf')
    for(let i=0;i<17;i++)rect((rand(256)+time*.41)%256,(rand(128)+time*.57)%128,2,2,i%2?'#fff1de':'#e97097')
  }
  const grass=night?['#acbee5','#ebf6fa','#91bbdd','#7693cb']:bloom?['#d77b75','#f6aa7a','#f9ca8f','#b75367']:
    forest?['#74aa47','#afca4b','#d9dd72','#44834a']:['#72aa53','#bccc5f','#ecda77','#438456']
  const path=night?['#d3e2fd','#adc7f7','#f8fdfe']:['#f8d486','#e4a362','#ffedb2']
  for(let x=0;x<256;x++){
    const y=110+Math.sin(x*.024)*4+rand(4)
    rect(x,y,1,60,grass[0]);rect(x,y+3,1,48,grass[1])
  }
  for(let i=0;i<250;i++)rect(rand(256),116+rand(44),1+rand(5),1+rand(2),grass[rand(3)])
  for(let x=0;x<256;x++){
    const y=128+Math.sin(x*.03)*4+rand(3)
    rect(x,y-2,1,16+rand(4),path[1]);rect(x,y,1,12+rand(4),path[0])
  }
  for(let j=0;j<56;j++){
    const x=rand(256)
    rect(x,129+Math.sin(x*.03)*4+rand(11),2+rand(5),1,path[1+rand(2)])
  }
  for(let j=0;j<60;j++){
    const x=rand(256),y=rand(2)===1?117+rand(6):152+rand(9)
    rect(x,y,1,4,grass[3]);rect(x-2,y+1,2,1,grass[0])
    if(j%3===1)continue
    const col=night?white:bloom?['#fff9dd','#ff6790'][j%2]:[white,'#ff935b','#ffdf43'][j%3]
    rect(x-2,y-1,5,2,col);rect(x-1,y-2,3,4,col);rect(x,y-1,1,2,'#f5af36')
  }
  for(const x of [-5,12,26,236,250])bushes(x,155,10+rand(10),grass[3],grass[0],grass[2])
  if(night)for(let j=0;j<36;j++)rect((rand(256)+time*.24)%256,(rand(160)+time*.52)%160,1,2,white)
}

// Use one pixel of dark edging on each shape, including equipment thumbnails.
function stamp(c,id,x,y,scale=1,sy=scale) {
  const art=items[id].art
  c.save()
  c.translate(Math.round(x),Math.round(y))
  c.scale(scale,sy)
  for(const edge of [true,false]) {
    art.forEach((line,row)=>{
      for(let i=0;i<line.length;i++){
        const char=line[i]
        if(char==='.')continue
        if(edge) {
          c.fillStyle=palette.k
          c.fillRect(i-1,row,3,1);c.fillRect(i,row-1,1,3)
        }else{
          c.fillStyle=palette[char]
          c.fillRect(i,row,1,1)
        }
      }
    })
  }
  c.restore()
}
function itemIcon(id) {
  const canvas=document.createElement('canvas')
  const art=items[id].art
  const w=Math.max(...art.map(r=>r.length)),h=art.length
  canvas.width=canvas.height=36
  stamp(canvas.getContext('2d'),id,(36-w)/2,(36-h)/2,1)
  canvas.style.setProperty('--scale',String(32/Math.max(w,h)))
  canvas.setAttribute('aria-hidden','true')
  return canvas
}

// Draw at native sheet resolution to keep clothing attached to the body
// across the four footfalls. The shadow always stays on the path.
const traveller = document.querySelector('#traveller')
const paws = [[45,31,253,228,33],[361,32,232,224,39],[672,32,233,225,40],[985,32,235,224,39],
              [49,347,234,228,43],[363,347,218,228,51]]
function drawDog(frame,shirt,hat) {
  const c=traveller.getContext('2d')
  const [x,y,w,h,left]=paws[frame]
  c.clearRect(0,0,320,352)
  c.drawImage(sheet,x,y,w,h,left,343-h,w,h)
  const sit=frame===5,dx=[0,1,2,1,5,13][frame],dy=[0,2,1,2,0,0][frame]
  if(shirt) stamp(c,shirt,sit?107:88+dx,sit?225:205+dy,sit?4:5,sit?4:5)
  if(hat) {
    const art=items[hat].art
    const width=Math.max(...art.map(r=>r.length))
    stamp(c,hat,115+dx-width*3,136+dy-art.length*6,6)
  }
}
