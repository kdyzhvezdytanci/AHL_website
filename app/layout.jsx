import './globals.css';
import Header from '@/components/Header';
import { getLeagues } from '@/lib/data';

export const metadata = {
  title: { default: 'League', template: '%s · League' },
  description: 'Articles, standings and team stats.',
};

export default function RootLayout({ children }) {
  return (
    <html lang="en">
      <body>
        <Header leagues={getLeagues()} />
        <main className="container">{children}</main>
        <footer className="container footer">© {new Date().getFullYear()} League</footer>
      </body>
    </html>
  );
}
