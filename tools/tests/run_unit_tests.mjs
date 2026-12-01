import { build } from 'esbuild';
import { mkdtempSync, readdirSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { spawnSync } from 'node:child_process';

const testsDir = resolve('tools/tests');
const entryPoints = readdirSync(testsDir)
  .filter((f) => f.endsWith('.test.ts'))
  .sort()
  .map((f) => join(testsDir, f));

if (entryPoints.length === 0) {
  console.error('No *.test.ts files found in tools/tests');
  process.exit(1);
}

const outDir = mkdtempSync(join(tmpdir(), 'ningshen-harmony-tests-'));

try {
  await build({
    entryPoints,
    outdir: outDir,
    bundle: true,
    format: 'esm',
    platform: 'node',
    target: 'node20',
    outExtension: { '.js': '.mjs' },
    loader: { '.ets': 'ts' },
    resolveExtensions: ['.ets', '.ts', '.js', '.mjs'],
    packages: 'external',
  });

  const builtFiles = readdirSync(outDir)
    .filter((f) => f.endsWith('.mjs'))
    .sort()
    .map((f) => join(outDir, f));

  const res = spawnSync(process.execPath, ['--test', ...builtFiles], {
    stdio: 'inherit',
  });
  process.exit(res.status ?? 1);
} finally {
  rmSync(outDir, { recursive: true, force: true });
}
