import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { javaRuntime } from './java_runtime.mjs';
const result = spawnSync('firebase', ['emulators:exec', '--project', 'demo-charge-r',
  '--config', 'firebase.test.json', '--only', 'firestore',
  'node --test --test-concurrency=1 --test-reporter=tap firebase/test/*.test.mjs'], {
    cwd: fileURLToPath(new URL('..', import.meta.url)), env: javaRuntime().env, stdio: 'inherit',
  });
if (result.error) throw result.error;
process.exit(result.status ?? 1);
