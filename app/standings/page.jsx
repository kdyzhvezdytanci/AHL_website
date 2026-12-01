import { redirect } from 'next/navigation';
import { getLeagues } from '@/lib/data';

export default function StandingsIndex() {
  redirect(`/standings/${getLeagues()[0].id}`);
}
