// Read-only comparison of the active production Firestore rules/indexes with source.
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('..', import.meta.url));
const project = 'charge-r';
const result = { project, readOnly: true, rules: {}, indexes: {} };
const normalizeIndexFields = fields => fields
  // Firestore's API adds an implicit __name__ field to deployed composite indexes.
  // It is not declared in firestore.indexes.json and does not make the source index missing.
  .filter(({ fieldPath }) => fieldPath !== '__name__')
  .map(({ fieldPath, order, arrayConfig }) => ({
    fieldPath, ...(order ? { order } : {}), ...(arrayConfig ? { arrayConfig } : {}),
  }));
try {
  const binary = (process.env.PATH ?? '').split(path.delimiter)
    .map(dir => path.join(dir, 'firebase')).find(candidate => fs.existsSync(candidate));
  if (!binary) throw Object.assign(new Error('Firebase CLI is not installed'), { code: 'CLI_MISSING' });
  const entry = fs.realpathSync(binary);
  const require = createRequire(entry);
  const cliLib = path.dirname(path.dirname(entry));
  const auth = require(path.join(cliLib, 'auth.js'));
  const account = auth.getProjectDefaultAccount(root);
  if (!account) throw Object.assign(new Error('Firebase CLI is not logged in'), { code: 'LOGIN_REQUIRED' });
  const { requireAuth } = require(path.join(cliLib, 'requireAuth.js'));
  await requireAuth({ project, projectRoot: root, nonInteractive: true, ...account });

  const api = require(path.join(cliLib, 'api.js'));
  const rulesApi = require(path.join(cliLib, 'gcp', 'rules.js'));
  const { Client } = require(path.join(cliLib, 'apiv2.js'));
  const firestoreApi = new Client({ urlPrefix: api.firestoreOrigin(), apiVersion: 'v1' });

  const releaseName = `projects/${project}/releases/cloud.firestore`;
  const releases = await rulesApi.listAllReleases(project);
  const release = releases.find(item => item.name === releaseName) ?? null;
  const localRules = fs.readFileSync(path.join(root, 'firestore.rules'), 'utf8');
  const localHash = crypto.createHash('sha256').update(localRules).digest('hex');
  if (release?.rulesetName) {
    const files = await rulesApi.getRulesetContent(release.rulesetName);
    const rulesFile = files.find(file => file.name.endsWith('firestore.rules'));
    const remoteHash = rulesFile
      ? crypto.createHash('sha256').update(rulesFile.content).digest('hex') : null;
    const snapshot = 'build/charge-r-production-firestore.rules';
    if (rulesFile) {
      fs.mkdirSync(path.join(root, 'build'), { recursive: true });
      fs.writeFileSync(path.join(root, snapshot), rulesFile.content, { mode: 0o600 });
    }
    result.rules = {
      releaseExists: true,
      ruleset: release.rulesetName,
      createdAt: release.createTime ?? null,
      localSourceMatches: remoteHash === localHash,
      localSnapshot: rulesFile ? snapshot : null,
    };
  } else {
    result.rules = { releaseExists: false, localSourceMatches: false };
  }

  const response = await firestoreApi.get(
    `/projects/${project}/databases/(default)/collectionGroups/-/indexes`,
  );
  const deployed = (response.body.indexes ?? []).map(index => ({
    collectionGroup: index.name.split('/collectionGroups/')[1]?.split('/indexes/')[0] ?? '',
    queryScope: index.queryScope,
    state: index.state,
    fields: normalizeIndexFields(index.fields ?? []),
  }));
  const local = JSON.parse(fs.readFileSync(path.join(root, 'firestore.indexes.json'), 'utf8'))
    .indexes.map(index => ({
      collectionGroup: index.collectionGroup,
      queryScope: index.queryScope,
      fields: normalizeIndexFields(index.fields),
    }));
  const missing = local.filter(expected => !deployed.some(actual =>
    actual.collectionGroup === expected.collectionGroup
    && actual.queryScope === expected.queryScope
    && JSON.stringify(actual.fields) === JSON.stringify(expected.fields)));
  result.indexes = {
    deployedCount: deployed.length,
    readyCount: deployed.filter(index => index.state === 'READY').length,
    requiredBySourceCount: local.length,
    missingRequired: missing,
  };
} catch (error) {
  result.error = {
    code: typeof error?.code === 'string' ? error.code : 'READ_FAILED',
    status: Number.isInteger(error?.status) ? error.status : undefined,
    message: String(error?.message ?? 'Read-only Firestore inspection failed')
      .replace(/\b(?:ya29\.|1\/\/)[A-Za-z0-9._~-]+/g, '[REDACTED]')
      .slice(0, 400),
  };
  process.exitCode = 1;
}
process.stdout.write(`${JSON.stringify(result, null, 2)}\n`);
