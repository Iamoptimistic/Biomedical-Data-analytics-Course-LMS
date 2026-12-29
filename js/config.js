/* Paste your Supabase Project URL and anon/public key below.
   Never put the service_role key in this file. */
const SUPABASE_URL = 'https://pehkzbfvmdextyocldjh.supabase.co';
const SUPABASE_ANON_KEY = 'sb_publishable_SCLQuI02KhK58EGOhLTtFg_i93fiPbm';
const supabaseClient = window.supabase.createClient(SUPABASE_URL, SUPABASE_ANON_KEY);
const COURSE_NAME = 'Biomedical Data Analytics';
const COURSE_FACILITATOR = 'Dr. Mobolaji Abdulateef Ayoola';
const TOTAL_WEEKS = 15;
const $ = (selector) => document.querySelector(selector);
const escapeHtml = (value='') => String(value).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
async function requireUser(){const {data:{user}}=await supabaseClient.auth.getUser();if(!user){location.href='index.html';return null;}return user;}
async function requireAdmin(){const user=await requireUser();if(!user)return null;const {data,error}=await supabaseClient.from('profiles').select('role,full_name').eq('id',user.id).single();if(error||data?.role!=='admin'){location.href='dashboard.html';return null;}return {user,profile:data};}
async function signOut(){await supabaseClient.auth.signOut();location.href='index.html';}
document.addEventListener('click',e=>{if(e.target.closest('[data-logout]'))signOut();});
document.addEventListener('DOMContentLoaded',()=>{document.querySelectorAll('[data-year]').forEach(el=>el.textContent=new Date().getFullYear());});
function youtubeEmbed(url){if(!url)return '';try{const u=new URL(url);if(u.hostname.includes('youtu.be'))return `https://www.youtube-nocookie.com/embed/${u.pathname.slice(1)}`;if(u.hostname.includes('youtube.com')){if(u.pathname==='/watch')return `https://www.youtube-nocookie.com/embed/${u.searchParams.get('v')}`;if(u.pathname.startsWith('/embed/'))return url;}if(u.hostname.includes('vimeo.com')){const id=u.pathname.split('/').filter(Boolean).pop();if(/^\d+$/.test(id))return `https://player.vimeo.com/video/${id}`;}return url;}catch{return '';}}
