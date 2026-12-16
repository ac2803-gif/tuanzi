// The page and the macOS travel window run the same clock. Commit the next
// trip's gifts when packing so a reload can't reroll a bag or lose its route.
const Trip = (() => {
  const places = [
    {name:'潮汐湾', minutes:2, unlock:0, finds:['sailor','skipper','shell','bottle'],
     notes:['退潮时，团子在灯塔下挖到一枚粉贝壳。','浪花把一封信送到了爪边，信上画着一艘船。']},
    {name:'松果林', minutes:4, unlock:1, finds:['ranger','sprout','acorn','mushroom'],
     notes:['松鼠从树洞里探出头，给团子塞了一颗橡果。','木屋旁的小蘑菇，到了晚上也亮着灯。']},
    {name:'花见町', minutes:6, unlock:3, finds:['kimono','blossom','dumpling','fan'],
     notes:['石桥那头的小店，最后一串团子留给了团子。','花瓣落满桥面，团子把春天装进了团扇。']},
    {name:'星眠岭', minutes:8, unlock:5, finds:['coat','wool','shard','star'],
     notes:['积雪里藏着一小块蓝冰，透过它能看到两个月亮。','天文台熄灯后，团子在雪地里捡到一颗星星。']}
  ]
  const limit = 8
  const keys = places.flatMap(p=>p.finds)
  const fresh = () => ({route:-1,auto:true,visits:[0,0,0,0],bag:[],owned:{},shirt:'',hat:'',trip:null})
  const total = s => s.visits.reduce((sum,n)=>sum+n,0)
  const unlocked = (s,n) => !!places[n] && total(s)>=places[n].unlock
  const slot = key => ['shirt','hat'][keys.indexOf(key)%4]
  const gear = trip => places[trip.to].finds[trip.gear]
  const souvenir = trip => places[trip.to].finds[2+trip.memory]
  function restore(json) {
    try {
      const s=JSON.parse(json)
      const valid=t=>Number.isInteger(t.to) && unlocked(s,t.to) && [0,1].includes(t.gear)
        && [0,1].includes(t.memory) && Number.isSafeInteger(t.start) && Number.isSafeInteger(t.end) && t.end>t.start
      if(!Array.isArray(s.visits) || s.visits.length!==places.length ||
         !s.visits.every(n=>Number.isSafeInteger(n)&&n>=0) || typeof s.auto!=='boolean' ||
         !Number.isInteger(s.route) || !(s.route===-1||unlocked(s,s.route)) ||
         !Array.isArray(s.bag) || s.bag.length>limit || !s.bag.every(valid) ||
         !s.owned || typeof s.owned!=='object' || Array.isArray(s.owned) ||
         !Object.entries(s.owned).every(([id,n])=>keys.includes(id)&&Number.isSafeInteger(n)&&n>0) ||
         !['shirt','hat'].every(k=>s[k]==='' || (s.owned[s[k]] && slot(s[k])===k)) ||
         !(s.trip===null || (valid(s.trip)&&s.bag.length<limit))) return fresh()
      return s
    } catch { return fresh() }
  }
  function next(s) {
    if(s.route>=0) return s.route
    // Take the least visited unlocked path, alternating regions on ties.
    return places.reduce((best,_,n)=>unlocked(s,n)&&s.visits[n]<s.visits[best]?n:best,0)
  }
  function depart(s, now) {
    if(s.trip || s.bag.length>=limit) return false
    const to=next(s), place=places[to]
    const seconds=total(s)===0 ? 20 : place.minutes*60
    const count=id=>(s.owned[id]||0)+s.bag.filter(t=>gear(t)===id||souvenir(t)===id).length
    function pick(i,tie) {
      const a=count(place.finds[i]), b=count(place.finds[i+1])
      return a===b ? tie : Number(a>b)
    }
    // Each destination has two outfits/accessories and two stories. Prefer
    // missing pieces, accounting for the owner's still-unopened luggage.
    s.trip={to,start:now,end:now+seconds*1000,gear:pick(0,s.visits[to] ? Number(Math.random()<0.5) : to%2),
            memory:pick(2,Number(Math.random()<0.5))}
    return true
  }
  function advance(s,now) {
    let arrivals=0
    while(s.trip && now>=s.trip.end) {
      const trip=s.trip
      s.bag.push(trip)
      s.visits[trip.to]++
      s.trip=null
      arrivals++
      if(s.auto) depart(s,trip.end)
    }
    return arrivals
  }
  function unpack(s,now) {
    const bags=s.bag.splice(0)
    for(const trip of bags) {
      for(const key of [gear(trip),souvenir(trip)]) s.owned[key]=(s.owned[key]||0)+1
    }
    if(bags.length===limit && s.auto) depart(s,now)
    return bags
  }
  function wear(s,key) {
    const which=slot(key)
    if(!which || !s.owned[key]) return false
    s[which]=s[which]===key?'':key
    return true
  }
  return {places,limit,keys,fresh,restore,total,unlocked,slot,gear,souvenir,next,depart,advance,unpack,wear}
})()
if(typeof module!=='undefined') module.exports=Trip
