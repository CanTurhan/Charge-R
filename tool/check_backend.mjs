// Run in a normal terminal when this agent environment cannot resolve Google
// services or listen on localhost. No production writes or deployments.
import fs from 'node:fs';
import path from 'node:path';
import { createHash } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('..', import.meta.url));
const build = path.join(root, 'build');
fs.mkdirSync(build, { recursive: true });
const hash = createHash('sha256');
for (const name of ['firestore.rules', 'firestore.indexes.json', 'config/moderation_policy.json', 'firebase/test/reviews.test.mjs']) {
  hash.update(name).update('\0').update(fs.readFileSync(path.join(root, name))).update('\0');
}
const result = { checkedAt: new Date().toISOString(), project: 'charge-r', productionWrites: false,
  sourceHash: hash.digest('hex'), liveReadCheckPassed: false, rulesTestsPassed: false };
const save = () => fs.writeFileSync(path.join(build, 'charge-r-backend-validation.json'), `${JSON.stringify(result, null, 2)}\n`);
save();
const read = spawnSync(process.execPath, ['tool/check_firebase_free.mjs'], { cwd: root, stdio: 'inherit' });
if (read.error || read.status !== 0) {
  process.stderr.write('Live read check incomplete. Local demo-project tests will still run independently.\n');
} else {
  result.liveReadCheckPassed = true;
}
save();
const rules = spawnSync(process.execPath, ['tool/run_firestore_tests.mjs'], {
  cwd: root, encoding: 'utf8', maxBuffer: 8 * 1024 * 1024,
});
const output = `${rules.stdout ?? ''}${rules.stderr ?? ''}`;
fs.writeFileSync(path.join(build, 'charge-r-firestore-tests.log'), output);
process.stdout.write(output);
const count = Number(output.match(/^# tests (\d+)$/m)?.[1] ?? 0);
const passed = Number(output.match(/^# pass (\d+)$/m)?.[1] ?? 0);
const failed = Number(output.match(/^# fail (\d+)$/m)?.[1] ?? 0);
result.rulesTestCount = count;
result.rulesTestPassCount = passed;
result.rulesTestFailCount = failed;
result.rulesTestsPassed = !rules.error && rules.status === 0 && count >= 10 && passed === count && failed === 0;
result.readyForFirestoreDeployment = result.liveReadCheckPassed && result.rulesTestsPassed;
result.blockedAt = [];
if (!result.liveReadCheckPassed) result.blockedAt.push('free-plan/database/email-sign-in check');
if (!result.rulesTestsPassed) result.blockedAt.push('local Firestore authorization tests');
save();
process.stdout.write(`Backend check saved; readyForFirestoreDeployment=${result.readyForFirestoreDeployment}. Nothing deployed.\n`);
process.exitCode = result.readyForFirestoreDeployment ? 0 : 1;
