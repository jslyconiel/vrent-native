const fs = require('node:fs');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const root = path.resolve(__dirname, '..');

function filesIn(directory) {
  return fs.readdirSync(directory, { withFileTypes: true }).flatMap((entry) => {
    const fullPath = path.join(directory, entry.name);

    if (entry.isDirectory()) {
      if (entry.name === 'node_modules') return [];
      return filesIn(fullPath);
    }

    if (/\.(?:c?js|mjs)$/.test(entry.name)) {
      return [fullPath];
    }

    return [];
  });
}

let failed = false;

for (const file of filesIn(root)) {
  const result = spawnSync(process.execPath, ['--check', file], {
    cwd: root,
    encoding: 'utf8',
  });

  if (result.status !== 0) {
    failed = true;
    process.stderr.write(`FAIL ${path.relative(root, file)}\n`);
    process.stderr.write(result.stderr || result.stdout);
  }
}

if (failed) process.exit(1);

console.log('All project-owned JavaScript source files passed node --check.');
