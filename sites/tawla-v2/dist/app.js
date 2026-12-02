const tabs = [...document.querySelectorAll('[data-role]')];
function showRole(key) {
  const role = roles[key];
  for (const tab of tabs) {const selected = tab.dataset.role === key;tab.setAttribute('aria-selected', String(selected));tab.tabIndex = selected ? 0 : -1;}
  document.querySelector('#role-panel').setAttribute('aria-labelledby', `tab-${key}`);
  document.querySelector('#role-kicker').textContent = `THE ${role.label.toUpperCase()} EXPERIENCE`;
  document.querySelector('#role-title').textContent = role.title;
  document.querySelector('#role-description').textContent = role.intro;
  document.querySelector('.role-symbol').textContent = {admin:'▦',cashier:'▣',waiter:'♧',customer:'⌘'}[key];
  const list = document.querySelector('#role-features');
  list.replaceChildren(...role.features.map(([title,description],i) => {
    const article = document.createElement('article');
    const number = document.createElement('span');number.textContent = `0${i+1}`;
    const heading = document.createElement('h4');heading.textContent = title;
    const text = document.createElement('p');text.textContent = description;
    article.append(number,heading,text);return article;
  }));
}
tabs.forEach((tab,index) => {
  tab.addEventListener('click',()=>showRole(tab.dataset.role));
  tab.addEventListener('keydown',event=>{
    let target;
    if(event.key==='ArrowRight') target=(index+1)%tabs.length;
    if(event.key==='ArrowLeft') target=(index+tabs.length-1)%tabs.length;
    if(event.key==='Home') target=0;
    if(event.key==='End') target=tabs.length-1;
    if(target!==undefined){event.preventDefault();showRole(tabs[target].dataset.role);tabs[target].focus();}
  });
});
let currentStep = 0;
const stepButtons = steps.map((step,i)=>{
  const button=document.createElement('button');
  const number=document.createElement('span');number.textContent=`0${i+1}`;
  const label=document.createElement('b');label.textContent=step[0];
  const arrow=document.createElement('i');arrow.textContent='↗';
  button.append(number,label,arrow);button.addEventListener('click',()=>showStep(i));
  document.querySelector('#step-list').append(button);return button;
});
function showStep(index){
  currentStep=index;
  stepButtons.forEach((button,i)=>{if(i===index)button.setAttribute('aria-current','step');else button.removeAttribute('aria-current');});
  document.querySelector('#step-count').textContent=`0${index+1} / 06`;
  document.querySelector('#step-title').textContent=steps[index][0];
  document.querySelector('#step-description').textContent=steps[index][1];
  document.querySelector('#step-recipient').textContent=steps[index][2];
  document.querySelector('#next-step').textContent=index===steps.length-1?'Replay journey ↺':'Next step →';
}
document.querySelector('#next-step').addEventListener('click',()=>showStep((currentStep+1)%steps.length));
document.querySelector('#reset-flow').addEventListener('click',()=>showStep(0));
document.querySelectorAll('[data-color]').forEach(button=>button.addEventListener('click',()=>{
  document.querySelector('#mini-menu').style.setProperty('--menu-accent',button.dataset.color);
  document.querySelectorAll('[data-color]').forEach(item=>item.setAttribute('aria-pressed',String(item===button)));
}));
showRole('admin');showStep(0);
