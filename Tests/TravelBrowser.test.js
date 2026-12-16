// Optional integration check with Playwright. Serve the standalone document
// directly from memory and reject any attempted external resource loads.
const {chromium}=require('playwright')
const assert=require('node:assert/strict')
const fs=require('node:fs')
const path=require('node:path')
const html=fs.readFileSync(path.join(__dirname,'../Travel.html'),'utf8')
const url='http://127.0.0.1/Travel.html'
const start=1750000000000
const errors=[]
async function open(browser){
  const page=await browser.newPage({viewport:{width:1030,height:680}})
  page.setDefaultTimeout(5000)
  page.on('pageerror',e=>errors.push(e.message))
  await page.route('**/*',route=>{
    if(route.request().url()===url)return route.fulfill({contentType:'text/html; charset=utf-8',body:html})
    errors.push(route.request().url())
    return route.abort()
  })
  await page.clock.setFixedTime(start)
  return page
}
async function test(browser){
  const page=await open(browser)
  await page.goto(url)
  await page.waitForFunction(()=>sheet.naturalWidth>0 && previousFrame)
  const click=sel=>page.locator(sel).click()
  const read=()=>page.evaluate(()=>state)
  assert.equal(await page.locator('.route:disabled').count(),3)
  await click('#action')
  const trip=(await read()).trip
  assert.equal(trip.end-trip.start,20000)
  await page.reload()
  assert.deepEqual((await read()).trip,trip)
  await page.clock.setFixedTime(start+20000)
  await page.waitForFunction(()=>state.bag.length===1)
  await click('#action')
  assert.equal(await page.locator('#gifts .item').count(),2)
  await page.keyboard.press('Escape')
  assert.equal((await read()).bag.length,1)
  await click('#action')
  await click('#dress')
  assert.equal((await read()).shirt,'sailor')
  assert.equal((await read()).trip.to,1)
  await click('#auto')
  await page.clock.setFixedTime(start+260000)
  await page.waitForFunction(()=>!state.trip)
  await click('#action')
  await click('#dress')
  assert.equal((await read()).hat,'sprout')
  assert.equal((await read()).shirt,'sailor')
  await page.reload()
  assert.equal((await read()).hat,'sprout')
  await click('#auto')
  await page.clock.setFixedTime(start+86400000)
  await page.reload()
  await page.waitForFunction(()=>state.bag.length===8)
  await click('#action')
  await click('#accept')
  assert.equal(Object.keys((await read()).owned).length,16)
  assert.equal((await read()).bag.length,0)
  assert.ok((await read()).trip)
  await click('[aria-controls=wardrobe]')
  await click('[data-key=coat]')
  await click('[data-key=blossom]')
  assert.equal((await read()).shirt,'coat')
  assert.equal((await read()).hat,'blossom')
  for(const width of [320,375,480,730,731,830,1030]){
    await page.setViewportSize({width,height:720})
    for(const tab of ['map','album','wardrobe']){
      await click('[aria-controls='+tab+']')
      assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),'overflow '+width+' '+tab)
    }
  }
  await click('#clear')
  assert.equal((await read()).shirt+(await read()).hat,'')
  const saved=JSON.stringify(await read())
  const bridge=await open(browser)
  await bridge.addInitScript(json=>{
    window.travelSave=json
    window.webkit={messageHandlers:{trip:{postMessage:save=>window.posted=JSON.parse(save)}}}
  },saved)
  await bridge.clock.setFixedTime(start+86400000)
  await bridge.goto(url)
  await bridge.locator('[aria-controls=wardrobe]').click()
  await bridge.locator('[data-key=skipper]').click()
  assert.equal(await bridge.evaluate(()=>posted.hat),'skipper')
  assert.equal(await bridge.evaluate(()=>localStorage.length),0)
  assert.deepEqual(errors,[])
  console.log('Travel UI, offline returns, dress-up, desktop message format and responsive layouts passed')
}
;(async()=>{
  const browser=await chromium.launch({executablePath:process.env.CHROMIUM})
  try{await test(browser)}finally{await browser.close()}
})()
