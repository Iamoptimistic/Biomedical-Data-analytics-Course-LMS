document.addEventListener('DOMContentLoaded',()=>{
 const form=$('#login-form');if(!form)return;
 form.addEventListener('submit',async e=>{e.preventDefault();const msg=$('#login-message'),btn=form.querySelector('button');msg.textContent='Checking your details…';msg.className='form-message';btn.disabled=true;
  const code=$('#access-code').value.trim().toUpperCase().replace(/\s+/g,'');const pin=$('#pin').value;
  if(!/^[A-Z0-9-]{4,40}$/.test(code)){msg.textContent='Enter a valid access code.';msg.classList.add('error');btn.disabled=false;return;}
  const email=`${code.toLowerCase()}@prima.invalid`;
  const {error}=await supabaseClient.auth.signInWithPassword({email,password:pin});
  if(error){msg.textContent='Sign-in failed. Check your access code and PIN, or contact the administrator.';msg.classList.add('error');btn.disabled=false;return;}
  const {data:profile}=await supabaseClient.from('profiles').select('role').single();location.href=profile?.role==='admin'?'admin.html':'dashboard.html';
 });
});
