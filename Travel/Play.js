const $=id=>document.getElementById(id)
const native=window.webkit?.messageHandlers?.trip
const storageKey='tuanzi.travel.v1'
const tabs=[...document.querySelectorAll('.tab')]
const svg=id=>'<svg aria-hidden="true"><use href="#'+id+'"/></svg>'
const find=id=>Trip.places.find(place=>place.finds.includes(id))
const button=(el,text)=>{if(el.innerHTML!==text)el.innerHTML=text}
const clock=ms=>{
  const s=Math.max(0,Math.ceil(ms/1000))
  return [Math.floor(s/60),s%60].map(n=>String(n).padStart(2,'0')).join(':')
}
let saved=''
try{saved=native?window.travelSave:localStorage.getItem(storageKey)}catch{}
let state=Trip.restore(saved)
function save(){
  try{
    const json=JSON.stringify(state)
    if(native)native.postMessage(json)
    else localStorage.setItem(storageKey,json)
  }catch{$('save').textContent='存储不可用，进度仅在本页有效'}
}
if(!native)window.addEventListener('storage',e=>{
  if(e.key!==storageKey)return
  $('receipt').close()
  state=Trip.restore(e.newValue)
  refresh()
})
const photos=Trip.places.map((p,i)=>{
  const c=document.createElement('canvas')
  c.width=256;c.height=160
  paintScene(c,i)
  return c.toDataURL()
})
function tab(index){
  tabs.forEach((b,i)=>{
    b.setAttribute('aria-selected',i===index)
    $(b.getAttribute('aria-controls')).hidden=i!==index
  })
}
tabs.forEach((b,i)=>{
  b.onclick=()=>tab(i)
  b.onkeydown=e=>{
    if(!['ArrowLeft','ArrowRight'].includes(e.key))return
    const n=(i+(e.key==='ArrowLeft'?2:1))%3
    tab(n);tabs[n].focus()
  }
})
function routes(){
  const total=Trip.total(state)
  $('random').setAttribute('aria-pressed',state.route===-1)
  $('routes').replaceChildren(...Trip.places.map((place,i)=>{
    const el=document.createElement('button'), open=Trip.unlocked(state,i)
    const picked=i===Trip.next(state)
    el.className='route'+(picked?' picked':'')
    el.disabled=!open
    el.setAttribute('aria-pressed',picked)
    const got=place.finds.filter(id=>state.owned[id]).length
    const length=total===0&&!state.trip?'20 秒':place.minutes+' 分钟'
    const info=open?length+' · 已收集 '+got+'/4':'再旅行 '+(place.unlock-total)+' 趟解锁'
    el.innerHTML='<img alt="" src="'+photos[i]+'"><span><b>'+place.name+'</b><small>'+info+'</small></span>'+
      (picked?svg('tick'):open?'':svg('lock'))
    el.onclick=()=>{state.route=i;save();routes();$('routes').children[i].focus();drawClock(true)}
    return el
  }))
  $('tip').textContent=state.trip?'途中可以选好下一站，抵达后再换路线。':
    state.route===-1?'优先去少走的地方，每趟带回两件礼物。':'已选定'+Trip.places[state.route].name+'，每趟带回一件穿搭和一件纪念品。'
}
function card(id,amount=0){
  const el=document.createElement(amount?'div':'button')
  el.className='item'
  const known=amount||state.owned[id]
  const title=known?items[id].name:find(id).name
  const badge=amount?(state.owned[id]?'':'新')+(amount>1?' ×'+amount:''):
    state[Trip.slot(id)]===id?'已穿戴':state.owned[id]>1?'×'+state.owned[id]:''
  el.innerHTML='<div class="icon"></div><small>'+title+'</small>'+(badge?'<span class="tag">'+badge+'</span>':'')
  el.querySelector('.icon').append(itemIcon(id))
  if(!amount) {
    el.disabled=!known
    el.title=known?items[id].description:'前往'+title+'寻找'
    if(Trip.slot(id))el.setAttribute('aria-pressed',state[Trip.slot(id)]===id)
    el.dataset.key=id
  }
  return el
}
let selected=''
function album(){
  const gems=Trip.keys.filter(id=>!Trip.slot(id)),found=gems.filter(id=>state.owned[id])
  if(!found.includes(selected))selected=found[0]
  $('collected').textContent=found.length+' / '+gems.length
  $('gems').replaceChildren(...gems.map(id=>{
    const el=card(id)
    el.classList.toggle('chosen',id===selected)
    el.onclick=()=>{selected=id;album();$('gems').querySelector('[data-key="'+id+'"]').focus()}
    return el
  }))
  if(!selected){$('story').textContent='每件纪念品都藏着一段旅途小故事。';return}
  const place=find(selected)
  $('story').innerHTML='<strong>'+items[selected].name+' · '+place.name+'</strong>'+place.notes[place.finds.indexOf(selected)-2]
}
function wardrobe(){
  for(const slot of ['shirt','hat']){
    $(slot+'s').replaceChildren(...Trip.keys.filter(id=>Trip.slot(id)===slot).map(id=>{
      const el=card(id)
      el.onclick=()=>{
        if(!Trip.wear(state,id))return
        save();wardrobe();cheer()
        $(slot+'s').querySelector('[data-key="'+id+'"]').focus()
      }
      return el
    }))
  }
  const ids=[state.shirt,state.hat].filter(Boolean)
  $('clear').disabled=!ids.length
  $('wearInfo').innerHTML=ids.length?'<strong>'+ids.map(id=>items[id].name).join(' ＋ ')+'</strong>'+
    ids.map(id=>items[id].description).join(''):'旅行带回的新衣服和饰品会挂在这里。点击穿戴，再点一次即可取下。'
}
let lastScene=-1, lastClock='', smileUntil=0
function cheer(){
  smileUntil=performance.now()+970
  $('pup').classList.remove('cheer')
  void $('pup').offsetWidth
  $('pup').classList.add('cheer')
}
$('pup').onclick=cheer
$('clear').onclick=()=>{state.shirt=state.hat='';save();wardrobe();cheer()}
$('random').onclick=()=>{state.route=-1;save();routes();drawClock(true)}
$('auto').onchange=()=>{
  settle()
  state.auto=$('auto').checked
  if(state.auto && Trip.total(state)>0)Trip.depart(state,Date.now())
  save();refresh()
}
function receipt(){
  const latest=state.bag.at(-1),p=Trip.places[latest.to]
  $('receipts').textContent=state.bag.length===1?'来自 · '+p.name:state.bag.length+' 趟旅行 · 最近一站 '+p.name
  $('memory').textContent=p.notes[latest.memory]
  const gifts={}
  for(const entry of state.bag)for(const key of [Trip.gear(entry),Trip.souvenir(entry)])gifts[key]=(gifts[key]||0)+1
  $('gifts').replaceChildren(...Object.keys(gifts).map(id=>card(id,gifts[id])))
  $('receipt').showModal()
}
function claim(dress){
  const bags=Trip.unpack(state,Date.now())
  for(const entry of bags){
    const id=Trip.gear(entry)
    if(dress)state[Trip.slot(id)]=id
    selected=Trip.souvenir(entry)
  }
  $('receipt').close()
  save();refresh();tab(dress?1:2);cheer()
}
$('accept').onclick=()=>claim(false)
$('dress').onclick=()=>claim(true)
$('action').onclick=()=>{
  settle()
  if(state.bag.length){receipt();return}
  if(Trip.depart(state,Date.now())){save();refresh()}
}
function drawClock(force=false){
  const t=state.trip,n=state.bag.length,now=Date.now(),remaining=t?clock(t.end-now):''
  const to=t?t.to:Trip.next(state)
  if(to!==lastScene){
    lastScene=to
    $('location').textContent=Trip.places[to].name
    paintScene($('scene'),to)
  }
  if(!force&&lastClock===remaining)return
  lastClock=remaining
  const place=Trip.places[to]
  $('progress').hidden=!t
  if(t)$('fill').style.width=Math.min(100,Math.max(0,(now-t.start)/(t.end-t.start)*100))+'%'
  $('action').disabled=!!t&&!n
  if(n) {
    $('heading').textContent='带回了 '+n+' 趟行李'
    $('explain').textContent=t?place.name+'探索中 · '+remaining:n===Trip.limit?'行李已满，拆包后可以继续旅行。':'快看看这次带回了什么。'
    button($('action'),svg('gift')+'拆开行李')
  } else if(t) {
    $('heading').textContent='正在探索'+place.name
    $('explain').textContent=state.auto?'回来后会自动出发。':'这趟结束后回家休息。'
    button($('action'),svg('clock')+remaining)
  } else {
    $('heading').textContent=Trip.total(state)?'下一站，'+place.name:'团子准备好啦！'
    $('explain').textContent=Trip.total(state)?'预计用时 '+place.minutes+' 分钟。':'第一次旅行只要 20 秒。'
    button($('action'),svg('go')+'出发旅行')
  }
}
function refresh(){
  $('auto').checked=state.auto
  $('times').textContent=Trip.total(state)
  $('count').textContent=Object.keys(state.owned).length+' / '+Trip.keys.length
  routes();wardrobe();album();drawClock(true)
}
function settle(){
  if($('receipt').open)return
  if(Trip.advance(state,Date.now())){save();refresh()}
  else drawClock()
}
const reduced=matchMedia('(prefers-reduced-motion:reduce)')
let previousFrame='',step=0
function animate(){
  if(document.hidden)return
  const now=performance.now()
  if(!reduced.matches && step++%2===0)paintScene($('scene'),lastScene,Math.floor(now/180))
  if(!sheet.naturalWidth)return
  // Walk two lengths of the lane, pausing to look around at each end.
  const t=state.trip&&!reduced.matches?(Math.max(0,Date.now()-state.trip.start)%20000)/1000:0
  const phase=t%10
  const distance=Math.min(1,phase/7)
  const left=t>=10
  if(now>=smileUntil){
    $('pup').style.left=(32+40*(left?1-distance:distance))+'%'
    $('pup').style.setProperty('--face',left?1:-1)
  }
  const frame=now<smileUntil?4:t&&phase<7?Math.floor(now/125)%4:5
  const key=[frame,state.shirt,state.hat].join()
  if(previousFrame!==key){drawDog(frame,state.shirt,state.hat);previousFrame=key}
}
function resume(){settle();animate()}
refresh();resume()
sheet.onload=animate
setInterval(animate,125)
setInterval(settle,500)
document.addEventListener('visibilitychange',()=>{if(!document.hidden)resume()})
window.addEventListener('pageshow',resume)
