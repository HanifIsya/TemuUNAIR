const port = process.env.CDP_PORT || '9223';
const pageUrl = process.env.CDP_PAGE_URL || 'http://localhost:8080';

async function pageTarget() {
  const list = await (await fetch(`http://localhost:${port}/json/list`)).json();
  const pages = list.filter((t) => t.type === 'page');
  return (
    pages.find((t) => t.url.startsWith(pageUrl)) ||
    pages.find((t) => t.url.startsWith('chrome://intro')) ||
    pages[0]
  );
}

function connect(url) {
  const ws = new WebSocket(url);
  let seq = 0;
  const pending = new Map();
  ws.onmessage = (event) => {
    const msg = JSON.parse(event.data);
    if (msg.id && pending.has(msg.id)) {
      const { resolve, reject } = pending.get(msg.id);
      pending.delete(msg.id);
      if (msg.error) reject(new Error(JSON.stringify(msg.error)));
      else resolve(msg.result);
    }
  };
  const open = new Promise((resolve, reject) => {
    ws.onopen = resolve;
    ws.onerror = reject;
  });
  const send = (method, params = {}) =>
    new Promise((resolve, reject) => {
      const id = ++seq;
      pending.set(id, { resolve, reject });
      ws.send(JSON.stringify({ id, method, params }));
    });
  return { ws, open, send };
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function main() {
  const [, , cmd, ...args] = process.argv;
  const target = await pageTarget();
  if (!target) throw new Error('no page target');
  const { ws, open, send } = connect(target.webSocketDebuggerUrl);
  await open;
  await send('Runtime.enable');
  await send('Page.enable');

  if (cmd === 'navigate') {
    await send('Page.navigate', { url: args[0] });
    await sleep(Number(args[1] || 6000));
    console.log('navigated');
  } else if (cmd === 'eval') {
    const res = await send('Runtime.evaluate', {
      expression: args[0],
      returnByValue: true,
      awaitPromise: true,
    });
    console.log(JSON.stringify(res.result?.value ?? res.result, null, 2));
  } else if (cmd === 'screenshot') {
    await send('Page.bringToFront');
    const res = await send('Page.captureScreenshot', { format: 'png' });
    require('fs').writeFileSync(args[0], Buffer.from(res.data, 'base64'));
    console.log(args[0]);
  } else if (cmd === 'inputs') {
    const res = await send('Runtime.evaluate', {
      expression: `JSON.stringify([...document.querySelectorAll('input,textarea')].map((e,i)=>({i,type:e.type,value:e.value,placeholder:e.placeholder,aria:e.getAttribute('aria-label')})))`,
      returnByValue: true,
    });
    console.log(res.result.value);
  } else if (cmd === 'setinput') {
    const index = Number(args[0]);
    const value = args[1] ?? '';
    const expr = `(()=>{const e=[...document.querySelectorAll('input,textarea')][${index}];if(!e)return 'missing';e.focus();e.value=${JSON.stringify(
      value,
    )};e.dispatchEvent(new Event('input',{bubbles:true}));e.dispatchEvent(new Event('change',{bubbles:true}));return {value:e.value,placeholder:e.placeholder};})()`;
    const res = await send('Runtime.evaluate', { expression: expr, returnByValue: true });
    console.log(JSON.stringify(res.result?.value));
  } else if (cmd === 'clicktext') {
    const text = args[0];
    const expr = `(()=>{const nodes=[...document.querySelectorAll('*')].filter(e=>e.children.length===0&&(e.textContent||'').trim().includes(${JSON.stringify(
      text,
    )}));const e=nodes[0];if(!e)return 'not found';e.click();return {tag:e.tagName,text:e.textContent.trim()};})()`;
    const res = await send('Runtime.evaluate', { expression: expr, returnByValue: true });
    console.log(JSON.stringify(res.result?.value));
  } else if (cmd === 'clickselector') {
    const sel = args[0];
    const expr = `(()=>{const e=document.querySelector(${JSON.stringify(
      sel,
    )});if(!e)return 'not found';e.click();return {tag:e.tagName,text:(e.textContent||'').trim().slice(0,80)};})()`;
    const res = await send('Runtime.evaluate', { expression: expr, returnByValue: true });
    console.log(JSON.stringify(res.result?.value));
  } else if (cmd === 'semantics') {
    const res = await send('Runtime.evaluate', {
      expression: `(()=>{const p=document.querySelector('flt-semantics-placeholder');if(p){p.click();return 'clicked placeholder';}return document.body.innerHTML.slice(0,300);})()`,
      returnByValue: true,
    });
    console.log(JSON.stringify(res.result?.value));
  } else {
    console.log('unknown command');
  }
  ws.close();
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
