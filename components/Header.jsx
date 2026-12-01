'use client';
import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { useEffect, useRef, useState } from 'react';

export default function Header({ leagues }) {
  const pathname = usePathname();
  const [open, setOpen] = useState(false);
  const [q, setQ] = useState('');
  const ref = useRef(null);

  useEffect(() => {
    setOpen(false);
    setQ('');
  }, [pathname]);

  useEffect(() => {
    const onDown = (e) => ref.current && !ref.current.contains(e.target) && setOpen(false);
    const onKey = (e) => e.key === 'Escape' && setOpen(false);
    document.addEventListener('mousedown', onDown);
    document.addEventListener('keydown', onKey);
    return () => {
      document.removeEventListener('mousedown', onDown);
      document.removeEventListener('keydown', onKey);
    };
  }, []);

  const needle = q.trim().toLowerCase();
  const groups = leagues
    .map((l) => ({ ...l, teams: l.teams.filter((t) => t.name.toLowerCase().includes(needle)) }))
    .filter((l) => l.teams.length);

  const cls = (prefix) => (pathname.startsWith(prefix) ? 'active' : '');

  return (
    <header className="header" ref={ref}>
      <div className="bar">
        <Link href="/" className="logo">League<span>.</span></Link>
        <nav>
          <Link href="/articles" className={cls('/articles')}>Articles</Link>
          <Link href="/standings" className={cls('/standings')}>Standings &amp; Stats</Link>
          <button
            type="button"
            className={`teams-btn ${cls('/teams')}`}
            aria-expanded={open}
            aria-controls="teams-panel"
            onClick={() => setOpen((o) => !o)}
          >
            Teams <span className={open ? 'caret up' : 'caret'}>▾</span>
          </button>
        </nav>
      </div>

      {open && (
        <div id="teams-panel" className="panel">
          <div className="panel-inner">
            <input
              type="search"
              placeholder="Search teams…"
              value={q}
              onChange={(e) => setQ(e.target.value)}
              autoFocus
              aria-label="Search teams"
            />
            <div className="groups">
              {groups.map((l) => (
                <div key={l.id}>
                  <h4>{l.name}</h4>
                  <ul>
                    {l.teams.map((t) => (
                      <li key={t.id}>
                        <Link href={`/teams/${l.id}/${t.id}`}>{t.name}</Link>
                      </li>
                    ))}
                  </ul>
                </div>
              ))}
              {groups.length === 0 && <p className="muted">No team found.</p>}
            </div>
          </div>
        </div>
      )}
    </header>
  );
}
