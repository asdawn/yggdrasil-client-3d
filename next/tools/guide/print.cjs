const {chromium}=require('playwright')
const path=require('path'), {pathToFileURL}=require('url'), fs=require('fs');
(async()=>{
 const dir=path.resolve(__dirname,'../../doc/guide'), root=path.resolve(dir,'../../..');
 const browser=await chromium.launch({executablePath:process.env.LOCAL_BROWSER||'C:/Program Files/Google/Chrome/Application/chrome.exe',headless:true,args:['--disable-background-networking','--disable-sync','--disable-extensions','--disable-gpu']});
 try{
 const page=await browser.newPage({viewport:{width:1280,height:1110},offline:true})
 const errors=[];page.on('pageerror',e=>errors.push(e.message))
 await page.goto(pathToFileURL(dir+'/Reliquia-Guide.html').href)
 await page.emulateMedia({media:"print"})
 await page.evaluate(async()=>{await document.fonts.ready;await Promise.all([...document.images].map(i=>i.decode()))})
 const check=await page.evaluate(()=>[...document.querySelectorAll('section')].slice(1).map(s=>{
  const body=s.querySelector('.matter'),end=s.querySelector('footer').getBoundingClientRect().top
  return [s.id,Math.floor(end-body.getBoundingClientRect().bottom),Math.max(0,...[...s.querySelectorAll('.scroll')].map(x=>x.scrollWidth-x.clientWidth))]
 }))
 console.log('clearance',check.map(r=>r[1]).join(' '),'issues',JSON.stringify(check.filter(r=>r[1]<8||r[2]>0)))
 const report=await page.evaluate(()=>[document.querySelectorAll('nav a').length,document.querySelectorAll('a[href^="#"]').length,[...document.links].every(a=>!!document.querySelector(a.hash)),document.getElementById("result").innerText,document.getElementById("gear").innerText])
 console.log('links and defaults',report)
 if(!report[2]||!report[3].includes("375")||!report[4].includes("2600"))throw Error('Invalid handbook')
 await page.pdf({path:dir+'/Reliquia-Guide.pdf',preferCSSPageSize:true,printBackground:true,outline:true,tagged:true})
 await page.selectOption('#job',{index:1})
 await page.selectOption('#kind',{index:1})
 if(!(await page.locator('#result').innerText()).includes('3000'))throw Error('hero xp')
 await page.fill('#level','200')
 if(!(await page.locator('#result').innerText()).includes('已满级'))throw Error('cap')
 await page.goto(pathToFileURL(dir+'/../cast/index.html').href)
 await page.fill('#find','斥候')
 await page.locator('button:visible').first().click()
 console.log('images',await page.locator('button').count(),'filter',await page.locator('button:visible').count(),'dialog',await page.locator('dialog').isVisible())
 if(errors.length)throw Error(errors)
 } finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
