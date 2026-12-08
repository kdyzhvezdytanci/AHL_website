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
    function handleClick(event) {
      if (ref.current && !ref.current.contains(event.target)) {
        setOpen(false);
      }
    }

    function handleKey(event) {
      if (event.key === 'Escape') {
        setOpen(false);
      }
    }

    document.addEventListener('mousedown', handleClick);
    document.addEventListener('keydown', handleKey);

    return () => {
      document.removeEventListener('mousedown', handleClick);
      document.removeEventListener('keydown', handleKey);
    };
  }, []);

  const search = q.trim().toLowerCase();

  const filteredLeagues = leagues
    .map((league) => ({
      ...league,
      teams: (league.teams || []).filter((team) =>
        team.name.toLowerCase().includes(search)
      ),
    }))
    .filter((league) => league.teams.length > 0);

  const closeMenu = () => setOpen(false);

  const NavigationLink = ({ href, children }) => (
    <Link
      href={href}
      onClick={closeMenu}
      className={pathname === href ? 'active' : ''}
    >
      {children}
    </Link>
  );

  return (
    <header className="trapezoid-header" ref={ref}>

      <div className="trapezoid-bar">

        <Link
          href="/"
          className="trapezoid-logo"
          onClick={closeMenu}
        >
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
          <span aria-hidden="true">
            {open ? '✕' : '☰'}
          </span>
        </button>

      </div>

      {open && (
        <nav
          id="trapezoid-navigation"
          className="trapezoid-navigation"
          aria-label="Main navigation"
        >
          <div className="trapezoid-navigation-inner">

            <div className="trapezoid-nav-group">
              <h3>GENERAL</h3>

              <NavigationLink href="/">
                Home
              </NavigationLink>

              <NavigationLink href="/articles">
                Articles
              </NavigationLink>

              <span className="trapezoid-coming">
                General hockey · Coming soon
              </span>
            </div>

            {LEAGUES.map((league) => (
              <div
                className="trapezoid-nav-group"
                key={league.id}
              >
                <h3>{league.name}</h3>

                <span className="trapezoid-coming">
                  Overview · Coming soon
                </span>

                <NavigationLink
                  href={`/standings/${league.id}`}
                >
                  Standings
                </NavigationLink>

                <span className="trapezoid-coming">
                  Team stats · Coming soon
                </span>

                <span className="trapezoid-coming">
                  Player stats · Coming soon
                </span>

              </div>
            ))}

          </div>

          <div className
