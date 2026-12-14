const db = supabase.createClient('https://zjvizjxoufwidzubryao.supabase.co','sb_publishable_PlbOya5GtFv19ieggqENfg_VRrOe0wM');
const $=id=>document.getElementById(id); const msg=(s)=>{$('message').textContent=s}; const el=(tag,text)=>{const e=document.createElement(tag);e.textContent=text;return e};
async function tournament(){const {data,error}=await db.from('tournaments').select('*').order('created_at',{ascending:false}).limit(1).single();if(error)throw error;return data}
