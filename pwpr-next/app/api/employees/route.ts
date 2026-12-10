import { createClient } from '@supabase/supabase-js';
export async function POST(req: Request) {
  try {
    const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
    const key = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;
    const secret = process.env.SUPABASE_SERVICE_ROLE_KEY;
    if (!url || !key || !secret) return Response.json({error:'Server not configured'}, {status:503});
    const token = req.headers.get('authorization')?.match(/^Bearer (\S+)$/i)?.[1];
    if (!token) return Response.json({error:'Unauthorized'}, {status:401});
    const auth = {persistSession:false, autoRefreshToken:false};
    const client = createClient(url,key,{auth,global:{headers:{Authorization:`Bearer ${token}`}}});
    const {data:{user},error} = await client.auth.getUser(token);
    if (error || !user) return Response.json({error:'Unauthorized'}, {status:401});
    const allowed = await client.rpc('is_sm');
    if (allowed.error || allowed.data !== true) return Response.json({error:'Forbidden'}, {status:403});
    const {name,email,password} = await req.json();
    if(typeof name !== 'string' || !name.trim() || name.length>100 || typeof email !== 'string' || email.length>254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email.trim()) || typeof password !== 'string' || password.length<12 || password.length>72) return Response.json({error:'Invalid fields'}, {status:400});
    const admin = createClient(url,secret,{auth});
    const r = await admin.auth.admin.createUser({email:email.trim(),password,email_confirm:false});
    if(r.error || !r.data.user) return Response.json({error:'Account creation failed'}, {status:400});
    const p = await client.from('staff').insert({id:r.data.user.id,name:name.trim(),role:'employee',active:true});
    if(p.error){const cleanup=await admin.auth.admin.deleteUser(r.data.user.id);return Response.json({error:cleanup.error?'Profile creation failed; administrator must review orphan account':'Profile creation failed'}, {status:400});}
    return Response.json({ok:true});
  } catch { return Response.json({error:'Request failed'}, {status:500}); }
}
