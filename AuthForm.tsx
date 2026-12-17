"use client";
import { useState } from "react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { supabase } from "@/lib/supabase";

export default function AuthForm({mode}:{mode:"login"|"signup"}) {
  const [email,setEmail]=useState(""); const [password,setPassword]=useState("");
  const [username,setUsername]=useState(""); const [error,setError]=useState(""); const [busy,setBusy]=useState(false);
  const router=useRouter(); const signup=mode==="signup";
  async function submit(e:React.FormEvent){
    e.preventDefault(); setBusy(true); setError("");
    try {
      const db=supabase();
      if(signup){
        const clean=username.toLowerCase().trim();
        if(!/^[a-z0-9_]{3,20}$/.test(clean)) throw new Error("Ник: 3–20 символов, латиница, цифры и _.");
        const {data,error}=await db.auth.signUp({email,password});
        if(error) throw error;
        if(data.user){
          const {error:profileError}=await db.from("profiles").insert({id:data.user.id,username:clean,display_name:clean});
          if(profileError) throw profileError;
        }
        setError("Аккаунт создан. Если включено подтверждение почты, проверь email.");
      } else {
        const {error}=await db.auth.signInWithPassword({email,password});
        if(error) throw error;
        router.push("/dashboard"); router.refresh();
      }
    } catch(e){setError(e instanceof Error?e.message:"Не удалось выполнить действие.");}
    finally{setBusy(false);}
  }
  return <main className="auth-page"><Link className="brand" href="/">WAXER<span>.</span></Link><form className="auth-card" onSubmit={submit}>
    <div className="eyebrow"><i/> YOUR ACCOUNT</div><h1>{signup?"Создай своё пространство":"С возвращением"}</h1><p>{signup?"Начни с имени, которое будет частью твоего адреса.":"Войди, чтобы управлять своим профилем."}</p>
    {signup&&<label>Никнейм<input value={username} onChange={e=>setUsername(e.target.value)} placeholder="your_name" minLength={3} maxLength={20} required/></label>}
    <label>Email<input type="email" value={email} onChange={e=>setEmail(e.target.value)} placeholder="you@example.com" required/></label>
    <label>Пароль<input type="password" value={password} onChange={e=>setPassword(e.target.value)} minLength={8} placeholder="Минимум 8 символов" required/></label>
    {error&&<div className="notice">{error}</div>}
    <button className="button primary full" disabled={busy}>{busy?"Подожди…":signup?"Создать аккаунт":"Войти"} <span>↗</span></button>
    <div className="auth-switch">{signup?"Уже есть аккаунт?":"Нет аккаунта?"} <Link href={signup?"/login":"/signup"}>{signup?"Войти":"Регистрация"}</Link></div>
  </form></main>;
}