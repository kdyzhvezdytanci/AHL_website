'use client';

import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { useEffect, useRef, useState } from 'react';

const LEAGUES = [
  { id: 'nhl', name: 'NHL' },
  { id: 'ahl', name: 'AHL' },
  { id: 'echl', name: 'ECHL' },
];

export default function Header({ leagues = [] }) {
  const pathname = usePathname();
  const [open, setOpen] = useState(false);
  const [q, setQ] = useState('');
  const ref = useRef(null);

  useEffect(() => {
    setOpen(false);
    setQ('');
  }, [pathname]);

  useEffect(() => {
    const onDown = (e) => {
      if (ref.current && !ref.current.contains(e.target)) setOpen(false);
    };
    const onKey = (e) => {
      if (e.key === 'Escape') setOpen(false);
    };
    document.addEventListener('mousedown', onDown);
    document.addEventListener('keydown', onKey);
    return () => {
      document.removeEventListener('mousedown', onDown);
      document.removeEventListener('keydown', onKey);
    };
  }, []);

  const needle = q.trim().toLowerCase();

  const groups = leagues
    .map((l) => ({
      ...l,
      teams: (l.teams || []).filter((t) => t.name.toLowerCase().includes(needle)),
    }))
    .filter((l) => l.teams.length > 0);

  const close = () => setOpen(false);
  const active = (href) => (pathname === href ? 'active' : '');

  return (
    <header className="trapezoid-header" ref={ref}>
      <div className="trapezoid-bar">
        <Link href="/" className="trapezoid-logo" onClick={close}>
          trapezoid<span>.blog</span>
        </Link>
        <button
          type="button"
          className="trapezoid-menu-button"
          aria-expanded={open}
          aria-controls="trapezoid-navigation"
          onClick={() => setOpen(!open)}
        >
          <span>{open ? 'Close' : 'Menu'}</span>
          <span aria-hidden="true">{open ? '✕' : '☰'}</span>
        </button>
      </div>

      {open && (
        <nav id="trapezoid-navigation" className="trapezoid-navigation" aria-label="Main navigation">
          <div className="trapezoid-navigation-inner">
            <div className="trapezoid-nav-group">
              <h3>GENERAL</h3>
              <Link href="/" className={active('/')} onClick={close}>Home</Link>
              <Link href="/articles" className={active('/articles')} onClick={close}>Articles</Link>
              <span className="trapezoid-coming">General hockey · Coming soon</span>
            </div>

            {LEAGUES.map((l) => (
              <div className="trapezoid-nav-group" key={l.id}>
                <h3>{l.name}</h3>
                <span className="trapezoid-coming">Overview · Coming soon</span>
                <Link href={`/standings/${l.id}`} className={active(`/standings/${l.id}`)} onClick={close}>
                  Standings
                </Link>
                <span className="trapezoid-coming">Team stats · Coming soon</span>
                <span className="trapezoid-coming">Player stats · Coming soon</span>
              </div>
            ))}
          </div>

          <div className="trapezoid-team-search">
            <h3>FIND A TEAM</h3>
            <input
              type="search"
              placeholder="Search teams..."
              value={q}
              onChange={(e) => setQ(e.target.value)}
              aria-label="Search hockey teams"
            />
            {needle && (
              <div className="trapezoid-search-results">
                {groups.map((l) => (
                  <div key={l.id}>
                    <h4>{l.name}</h4>
                    {l.teams.map((t) => (
                      <Link key={t.id} href={`/teams/${l.id}/${t.id}`} onClick={close}>
                        {t.name}
                      </Link>
                    ))}
                  </div>
                ))}
                {groups.length === 0 && <p>No team found.</p>}
              </div>
            )}
          </div>
        </nav>
      )}
    </header>
  );
}
