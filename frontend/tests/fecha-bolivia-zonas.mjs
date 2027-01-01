import { spawnSync } from 'node:child_process';
for (const TZ of ['UTC', 'America/La_Paz', 'Asia/Tokyo', 'America/Los_Angeles']) {
  const result = spawnSync(process.execPath, ['--test', 'tests/fecha-bolivia.test.mjs'], {
    env: { ...process.env, TZ }, encoding: 'utf8',
  });
  console.log(`TZ=${TZ}: ${result.status === 0 ? 'PASS' : 'FAIL'}`);
  if (result.status !== 0) {
    console.log(result.stdout, result.stderr);
    process.exitCode = 1;
  }
}
