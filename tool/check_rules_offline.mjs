import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { javaRuntime } from './java_runtime.mjs';
const root = fileURLToPath(new URL('..', import.meta.url));
const jar = process.env.CHARGER_FIRESTORE_EMULATOR_JAR ?? path.join(os.homedir(), '.cache', 'firebase', 'emulators', 'cloud-firestore-emulator-v1.19.8.jar');
if (!fs.existsSync(jar)) throw new Error('Cached emulator JAR not found. Set CHARGER_FIRESTORE_EMULATOR_JAR or use npm run test:rules.');
const java = javaRuntime();
const result = spawnSync(java.executable, ['-cp', jar, 'tool/CheckFirestoreRules.java',
  'firestore.rules', 'config/moderation_policy.json', 'firebase/test/moderation-vectors.json'],
  { cwd: root, env: java.env, stdio: 'inherit' });
if (result.error) throw result.error;
process.exit(result.status ?? 1);
