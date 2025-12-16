import type { Route } from './+types/home';
import { Welcome } from '../welcome/welcome';

export function meta({}: Route.MetaArgs) {
  return [{ title: 'IoT Network Analytics Dashboard' }, { name: 'description', content: 'Analyze IoT sensor readings, validation rates, latency, and more' }];
}

export default function Home() {
  return <Welcome />;
}
