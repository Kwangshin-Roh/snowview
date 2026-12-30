const proxy=u=>'/fetch?'+encodeURIComponent(u)
class Loader extends Hls.DefaultConfig.loader{
 load(ctx,cfg,cb){
 const url=ctx.url
 super.load({...ctx,url:proxy(url)},cfg,{...cb,onSuccess:(res,stats,_,net)=>cb.onSuccess({...res,url},stats,ctx,net)})
 }
}
function play(box,url,resortId){
 let active=true,h,t,interval
 const stop=()=>{active=false;clearTimeout(t);clearInterval(interval);h?.destroy();box.replaceChildren()}
 const fail=msg=>{if(!active)return;stop();let btn=document.createElement('button');btn.textContent=msg+' · 다시 재생';btn.onclick=()=>{dispose=play(box,url,resortId)};box.append(btn)}
 let dispose=stop
 box.textContent='연결 중…'
 const limit=saving()?20:0
 if(limit)t=setTimeout(()=>fail(limit+'초 정지'),limit*1000)
 async function start(){
 let u=url
 if(u.includes('mdysresort')){
 const html=await (await fetch(proxy(u))).text()
 u=html.match(/https?:\/\/muju\.cache\.cdn\.cloudn\.co\.kr\/[^"'<>\s]+/)[0].replaceAll('&amp;','&')
 }
 if(!active)return
 const tag=u.includes('m3u8')?'video':u.endsWith('.jpg')?'img':'iframe'
 const el=document.createElement(tag);box.append(el)
 el.style.transform=transform()
 if(tag==='video'){
 el.muted=true;el.autoplay=true
 h=new Hls({loader:Loader,enableWorker:false,maxBufferLength:8,backBufferLength:5})
 h.on(Hls.Events.ERROR,(_,e)=>{log(e.details);if(e.fatal)fail('연결 실패')})
 el.onplaying=()=>{if(!limit&&resortId===4&&!t)t=setTimeout(()=>fail("재생 종료"),30000);log([url,el.videoWidth,el.videoHeight])}
 h.attachMedia(el);h.loadSource(u)
 }else if(tag==='img'){
 el.onerror=()=>fail('사진 로드 실패');el.src=u;interval=setInterval(()=>el.src=u+'?t='+Date.now(),60000)
 }else{
 el.allow='autoplay; encrypted-media; fullscreen';el.src=u.startsWith('https:')?u:'https://www.youtube.com/embed/'+u+'?autoplay=1&mute=1&playsinline=1'
 }
 }
 start().catch(()=>fail('연결 실패'))
 return ()=>dispose()
}

const grid=document.querySelector('main'),test=location.search==='?test',log=x=>{if(test)chrome.webview.postMessage(x)}
window.onerror=(m,u,l)=>log([m,l])
let page=0,picks=[],focusSlot=-1,clean=[],scale=1,x=0,y=0
const saving=()=>metered||mode.selectedIndex===1
mode.selectedIndex=localStorage.always==='1'?1:0
if(metered)mode.options[0].text='자동 · 20초'
mode.onchange=()=>{localStorage.always=mode.selectedIndex;draw()}
site.onclick=e=>{if(saving()&&!confirm('공식웹캠 페이지에는 20초 자동 정지가 적용되지 않습니다. 여시겠어요?'))e.preventDefault()}
rotate.onclick=()=>chrome.webview.postMessage(1)
onresize=()=>rotate.textContent=innerWidth>innerHeight?'세로':'가로'
onresize()
function resortsMenu(sel,id,counts){
 sel.replaceChildren()
 resorts.forEach(({name,feeds},i)=>{
 if((i>=7)===!!region.selectedIndex)sel.add(new Option(name+(counts?' · '+feeds.length+'개'+(i===4?' (30초)':''):''),i))
 })
 sel.value=id
}
region.onchange=()=>{resortsMenu(place,region.selectedIndex?7:0,true);load()}
place.onchange=()=>load()
function load(p=0){
 page=p;focusSlot=-1
 picks=resorts[place.value].feeds.slice(p*4,p*4+4).map((_,i)=>[+place.value,p*4+i])
 draw()
}
function transform(){return 'translate('+x+'px,'+y+'px) scale('+scale+')'}
function zoom(n,dx=0,dy=0){
 const box=grid.querySelector('div')
 if(!box||focusSlot<0)return
 scale=Math.min(5,Math.max(1,n))
 const clamp=(v,size)=>Math.sign(v)*Math.min(Math.abs(v),size*(scale-1)/2)
 x=clamp(dx,box.clientWidth);y=clamp(dy,box.clientHeight)
 const el=box.querySelector('video,img,iframe')
 if(el)el.style.transform=transform()
 box.classList.toggle('drag',scale>1)
 next.textContent=scale>=4?'원래대로':'확대 ×'+(scale>=2?4:2)
}
function gestures(box,i){
 let start,moved,timer
 box.onpointerdown=e=>{
 if(e.target.tagName==='BUTTON')return
 start=[e.clientX,e.clientY,x,y];moved=false;box.setPointerCapture(e.pointerId)
 }
 box.onpointermove=e=>{
 if(!start)return
 let dx=e.clientX-start[0],dy=e.clientY-start[1]
 if(Math.hypot(dx,dy)>4)moved=true
 if(moved&&scale>1)zoom(scale,start[2]+dx,start[3]+dy)
 }
 box.onpointercancel=()=>start=null
 box.onpointerup=()=>{
 if(!start)return
 start=null
 if(moved)return
 if(focusSlot<0){focusSlot=i;draw();return}
 clearTimeout(timer);timer=setTimeout(()=>{if(box.isConnected)scale>1?zoom(1):back.click()},260)
 }
 box.ondblclick=()=>{clearTimeout(timer);zoom(scale>1?1:2)}
 box.onwheel=e=>{if(focusSlot>=0){e.preventDefault();zoom(scale+(e.deltaY<0?.25:-.25),x,y)}}
}
function draw(){
 clean.forEach(fn=>fn());clean=[];grid.replaceChildren()
 scale=1;x=y=0
 const single=focusSlot>=0,r=resorts[place.value],pages=Math.ceil(r.feeds.length/4)
 site.href=r.site
 region.hidden=single;rotate.hidden=!single;back.hidden=!single;place.hidden=single
 next.hidden=!single&&pages===1
 next.textContent=single?'확대 ×2':(page+1)+' / '+pages+'　›'
 next.onclick=()=>single?zoom(scale>=4?1:scale>=2?4:2):load((page+1)%pages)
 grid.classList.toggle('single',single||picks.length===1)
 if(document.hidden)return
 picks.forEach(([id,cam],i)=>{
 if(single&&focusSlot!==i)return
 const card=document.createElement('article')
 card.innerHTML='<section><b>0'+(i+1)+'</b><select aria-label="칸별 스키장"></select><select aria-label="슬로프"></select><button>'+(single?'목록':'크게 보기')+'</button></section><div></div>'
 grid.append(card)
 const [res,feed]=card.querySelectorAll('select'),box=card.lastChild
 resortsMenu(res,id,false)
 function slopes(k){
 feed.replaceChildren()
 resorts[res.value].feeds.forEach(([name],j)=>feed.add(new Option(name,j)))
 feed.value=k
 }
 function update(){
 clean[i]?.()
 if(single)zoom(1)
 picks[i]=[+res.value,+feed.value]
 clean[i]=play(box,resorts[res.value].feeds[feed.value][1],+res.value)
 }
 slopes(cam);update()
 res.onchange=()=>{slopes(0);update()};feed.onchange=update
 card.querySelector('button').onclick=()=>{focusSlot=single?-1:i;draw()}
 gestures(box,i)
 })
}
back.onclick=()=>{focusSlot=-1;draw()}
document.onvisibilitychange=draw
document.onkeydown=e=>{if(e.key==='Escape'&&focusSlot>=0)back.click()}
region.onchange()
if(test)setTimeout(()=>{
 const check=b=>{if(!b)throw Error('test failed')}
 check(grid.children.length===4)
 const [s,f]=grid.querySelectorAll('select')
 s.value=3;s.onchange();f.value=2;f.onchange()
 check(f.selectedOptions[0].text==='5·6번 슬로프'&&picks[1][0]===0)
 grid.querySelector('button').click();next.click();check(scale===2);next.click();check(scale===4)
 back.click();check(picks[0][0]===3);next.click();check(grid.children.length===3)
 region.selectedIndex=1;region.onchange();check(place.options.length===9&&grid.querySelectorAll('iframe').length===4)
 log('Android controls passed');region.selectedIndex=0;region.onchange();place.value=3;load()
},7000)

