const esc = (s) => s.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const shell = (title, body) => `<!doctype html><html lang="ko"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>${title} · 엄마의 기억</title>
<style>body{font:17px/1.7 system-ui,sans-serif;max-width:680px;margin:0 auto;padding:32px 20px 80px;color:#24201c;background:#f4f1eb}
h1{font-size:28px;line-height:1.3}a{color:#8a5d3b}h2{font-size:20px;margin-top:36px}label{display:block;margin:16px 0}
input{display:block;width:100%;box-sizing:border-box;font:inherit;padding:12px;border:1px solid #8c8172;border-radius:14px}
button{font:inherit;font-weight:700;padding:14px 20px;border:0;border-radius:14px;background:#bf3326;color:#fff}</style>
<h1>${title}</h1>${body}</html>`;

export const privacyPage = (email) => shell('개인정보 처리방침', `
<p>엄마의 기억은 가족이 일정을 함께 챙기기 위한 앱입니다. 필요한 정보만 모으고, 광고나 분석 목적으로 쓰지 않습니다.</p>
<h2>모으는 정보</h2><ul>
<li>보호자 아이디와 비밀번호(비밀번호는 원래 글자를 알 수 없게 바꿔 저장)</li>
<li>사용하시는 분을 부르는 이름</li>
<li>보호자나 본인이 넣은 일정과 메모. 약·병원 일정처럼 건강에 관한 내용이 포함될 수 있습니다.</li>
<li>일정을 확인하고 마친 시각, 앱을 연 시각, 놀이 결과, 사진을 본 횟수</li>
<li>보호자가 올린 사진과 설명. 사진 파일에 담긴 촬영 정보가 포함될 수 있습니다.</li></ul>
<h2>쓰는 목적</h2><p>일정을 알려 드리고, 연결된 보호자에게 기록을 보여 드리는 데에만 씁니다.</p>
<h2>보여 주는 범위</h2><p>같은 가족 계정으로 연결된 기기에서만 볼 수 있습니다. 다른 사람이나 회사에 팔거나 제공하지 않습니다.</p>
<h2>보관과 삭제</h2><p>계정을 지울 때까지 보관합니다. 앱의 설정이나 <a href="/delete-account">계정 삭제 페이지</a>에서 지우면 서버의 모든 자료가 바로 삭제됩니다.</p>
<h2>문의</h2><p>${email ? esc(email) : '(출시 전에 문의 이메일을 CONTACT_EMAIL로 설정해야 합니다)'}</p>`);

export const deletePage = () => shell('계정 삭제', `
<p>보호자 계정과 일정, 기록, 사진이 모두 지워집니다. 되돌릴 수 없습니다.</p>
<form id="f"><label>아이디<input name="login" autocomplete="username" required></label>
<label>비밀번호<input name="password" type="password" autocomplete="current-password" required></label>
<button>계정과 모든 자료 삭제</button></form><p id="m" role="status"></p>
<script>f.onsubmit=async(e)=>{e.preventDefault();if(!confirm('정말 모두 지울까요?'))return;
try{const r=await fetch('/api/care/delete-account',{method:'POST',body:JSON.stringify(Object.fromEntries(new FormData(f)))});
const j=await r.json();m.textContent=r.ok?'모두 삭제했습니다.':j.error;if(r.ok)f.remove()}catch{m.textContent='인터넷 연결을 확인해 주세요.'}}</script>`);
