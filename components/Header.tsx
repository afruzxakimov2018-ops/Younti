'use client';
import Link from 'next/link';
import { useEffect, useState } from 'react';
import { useRouter } from 'next/navigation';
import { Search, Plus, LogIn, LogOut, Menu, Sun, Moon } from 'lucide-react';
import { supabase } from '@/lib/supabase';
export function Header() {
 const [user,setUser]=useState<string|null>(null),[q,setQ]=useState(''),[dark,setDark]=useState(true); const router=useRouter();
 useEffect(()=>{ try { const s=supabase(); s.auth.getUser().then(({data})=>setUser(data.user?.id??null)); const {data:{subscription}}=s.auth.onAuthStateChange((_e,session)=>setUser(session?.user.id??null)); return ()=>subscription.unsubscribe(); } catch {} },[]);
 function search(e:React.FormEvent){e.preventDefault();router.push(`/?q=${encodeURIComponent(q)}`)}
 return <header className="topbar"><Link href="/" className="brand"><span className="brandmark">▶</span><b>YOUINTU</b></Link><form className="search" onSubmit={search}><input value={q} onChange={e=>setQ(e.target.value)} placeholder="Найти видео или автора..."/><button aria-label="Поиск"><Search size={18}/></button></form><nav><Link href="/upload" className="navbtn"><Plus size={18}/> Создать</Link>{user?<button className="navbtn" onClick={async()=>{await supabase().auth.signOut();router.refresh()}}><LogOut size={17}/> Выйти</button>:<Link className="navbtn" href="/login"><LogIn size={17}/> Войти</Link>}<button className="iconbtn" title="Переключить тему" onClick={()=>{setDark(!dark);document.documentElement.dataset.theme=dark?'light':'dark'}}>{dark?<Sun size={18}/>:<Moon size={18}/>}</button></nav></header>
}
