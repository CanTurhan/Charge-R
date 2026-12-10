// Read-only: checks only Charge-R's billing, database and email sign-in settings.
// Uses the installed Firebase CLI's current login without printing credentials.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('..', import.meta.url));
const project = 'charge-r';
const report = { checkedAt: new Date().toISOString(), project, readOnly: true, checks: {} };
function safeError(error) {
  const codes = new Set();
  const statuses = new Set();
  const messages = new Set();
  const reasons = new Set();
  const seen = new Set();
  const queue = [error];
  while (queue.length && seen.size < 40) {
    const value = queue.shift();
    if (!value || typeof value !== 'object' || seen.has(value)) continue;
    seen.add(value);
    const message = String(value.message ?? '');
    if (message) messages.add(message.replace(/\b(?:ya29\.|1\/\/)[A-Za-z0-9._~-]+/g, '[REDACTED]').slice(0, 600));
    for (const code of message.match(/\b(?:ENOTFOUND|EAI_AGAIN|EPERM|EACCES|ECONNREFUSED|ECONNRESET|ETIMEDOUT|ENETUNREACH|EHOSTUNREACH)\b/g) ?? []) codes.add(code);
    if (typeof value.code === 'string' && /^[A-Z_]{3,30}$/.test(value.code)) codes.add(value.code);
    for (const item of [value.reason, value.status]) if (typeof item === 'string' && /^[A-Z_]{3,80}$/.test(item)) reasons.add(item);
    for (const number of [value.status, value.statusCode]) if (Number.isInteger(number)) statuses.add(number);
    for (const field of ['original', 'cause', 'context', 'error', 'response', 'body']) queue.push(value[field]);
    if (Array.isArray(value.details)) queue.push(...value.details);
  }
  return { ok: false, errorType: error?.name ?? 'Error', networkCodes: [...codes], httpStatuses: [...statuses], reasons: [...reasons], messages: [...messages].slice(0, 4) };
}
try {
  const binary = (process.env.PATH ?? '').split(path.delimiter)
    .map(dir => path.join(dir, 'firebase')).find(candidate => fs.existsSync(candidate));
  if (!binary) throw new Error('Firebase CLI not installed');
  const entry = fs.realpathSync(binary);
  const require = createRequire(entry);
  const cliLib = path.dirname(path.dirname(entry));
  const auth = require(path.join(cliLib, 'auth.js'));
  const account = auth.getProjectDefaultAccount(root);
  if (!account) {
    report.checks.login = { ok: false, action: 'Run firebase login --reauth in your terminal.' };
  } else {
    const { requireAuth } = require(path.join(cliLib, 'requireAuth.js'));
    await requireAuth({ project, projectRoot: root, nonInteractive: true, ...account });
    const { Client } = require(path.join(cliLib, 'apiv2.js'));
    const api = require(path.join(cliLib, 'api.js'));
    const billing = new Client({ urlPrefix: api.cloudbillingOrigin(), apiVersion: 'v1' });
    const firestore = new Client({ urlPrefix: api.firestoreOrigin(), apiVersion: 'v1' });
    const identity = new Client({ urlPrefix: api.identityOrigin(), auth: true });
    const jobs = [
      ['billing', () => billing.get(`/projects/${project}/billingInfo`), body => ({ enabled: body.billingEnabled })],
      ['firestore', () => firestore.get(`/projects/${project}/databases/(default)`), body => ({ location: body.locationId, type: body.type, edition: body.databaseEdition })],
      ['emailSignIn', () => identity.get(`/admin/v2/projects/${project}/config`, { headers: { 'x-goog-user-project': project } }), body => ({ enabled: body.signIn?.email?.enabled === true, passwordRequired: body.signIn?.email?.passwordRequired === true })],
    ];
    const outcomes = await Promise.allSettled(jobs.map(([, run]) => run()));
    outcomes.forEach((outcome, index) => {
      const [name, , select] = jobs[index];
      report.checks[name] = outcome.status === 'fulfilled'
        ? { ok: true, ...select(outcome.value.body) } : safeError(outcome.reason);
    });
  }
} catch (error) {
  report.checks.access = safeError(error);
}
report.readyForRulesValidation = report.checks.billing?.ok === true
  && report.checks.billing.enabled === false && report.checks.firestore?.ok === true
  && report.checks.emailSignIn?.ok === true && report.checks.emailSignIn.enabled === true
  && report.checks.emailSignIn.passwordRequired === true;
fs.mkdirSync(path.join(root, 'build'), { recursive: true });
fs.writeFileSync(path.join(root, 'build/charge-r-firebase-validation.json'), `${JSON.stringify(report, null, 2)}\n`);
process.stdout.write(`${JSON.stringify(report, null, 2)}\n`);
process.exitCode = report.readyForRulesValidation ? 0 : 1;
