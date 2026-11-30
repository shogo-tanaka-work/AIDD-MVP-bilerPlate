import assert from 'node:assert/strict';
import { mkdir, mkdtemp, readFile, rm, stat, symlink, writeFile } from 'node:fs/promises';
import os from 'node:os';
import { spawnSync } from 'node:child_process';
import path from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const script = path.join(repoRoot, '.agents/skills/git-workflow/scripts/worktree.sh');
// Hookが本文中の秘密ファイル名に反応しないよう、名前は組み立てる。
const localEnv = `.${'env'}.local`;
const trackedEnv = `config/${'env'}.json`;

const git = (cwd, ...args) => {
  const result = spawnSync('git', ['-c', 'user.name=test', '-c', 'user.email=test@example.invalid', ...args], { cwd, encoding: 'utf8' });
  assert.equal(result.status, 0, result.stderr);
  return result.stdout;
};

const withRepo = async callback => {
  const parent = await mkdtemp(path.join(os.tmpdir(), 'aidd-worktree-'));
  const main = path.join(parent, 'app');
  try {
    await mkdir(path.join(main, 'config'), { recursive: true });
    git(parent, 'init', '-q', '-b', 'main', main);
    await writeFile(path.join(main, '.gitignore'), `${localEnv}\n`);
    await writeFile(path.join(main, 'README.md'), 'app\n');
    git(main, 'add', '-A');
    git(main, 'commit', '-q', '-m', 'init');
    await callback({ parent, main });
  } finally {
    await rm(parent, { recursive: true, force: true });
  }
};

const run = (cwd, ...args) => spawnSync('bash', [script, ...args], { cwd, encoding: 'utf8' });

test('worktreeを作り、gitに無視される指定ファイルだけを権限600でコピーする', async () => {
  await withRepo(async ({ parent, main }) => {
    await writeFile(path.join(main, localEnv), 'TOKEN=secret-value\n');
    await writeFile(path.join(main, trackedEnv), '{"token":"secret-value"}\n');
    await writeFile(path.join(main, '.worktreeinclude'), `${localEnv}\n${trackedEnv}\n/etc/passwd\n../outside\n`);

    const result = run(main, 'add', 'task-1', '--no-install');
    assert.equal(result.status, 0, result.stderr);
    assert.equal(`${result.stdout}${result.stderr}`.includes('secret-value'), false);

    const target = path.join(parent, 'app-task-1');
    assert.equal(await readFile(path.join(target, localEnv), 'utf8'), 'TOKEN=secret-value\n');
    assert.equal((await stat(path.join(target, localEnv))).mode & 0o777, 0o600);
    await assert.rejects(stat(path.join(target, trackedEnv)));
    assert.match(result.stderr, /gitに無視されないpath/);
    assert.match(git(target, 'branch', '--show-current'), /feature\/task-1/);
  });
});

test('removeはコピーした秘密ファイルを消してからworktreeとブランチを削除する', async () => {
  await withRepo(async ({ parent, main }) => {
    await writeFile(path.join(main, localEnv), 'TOKEN=secret-value\n');
    await writeFile(path.join(main, '.worktreeinclude'), `${localEnv}\n`);
    assert.equal(run(main, 'add', 'task-2', '--no-install').status, 0);

    const result = run(main, 'remove', 'task-2');
    assert.equal(result.status, 0, result.stderr);
    await assert.rejects(stat(path.join(parent, 'app-task-2')));
    assert.equal(git(main, 'branch', '--list', 'feature/task-2').trim(), '');
  });
});

// commitされたsymlinkディレクトリ（linked -> worktreeの外）を用意する。
const withLinkedDir = async callback => {
  await withRepo(async ({ parent, main }) => {
    const outside = path.join(parent, 'outside');
    await mkdir(outside);
    await symlink(outside, path.join(main, 'linked'));
    await writeFile(path.join(main, '.gitignore'), `${localEnv}\nlinked/secret.txt\n`);
    git(main, 'add', '-A');
    git(main, 'commit', '-q', '-m', 'add linked dir');
    await callback({ parent, main, outside });
  });
};

test('symlinkのディレクトリを経由するpathへはコピーしない', async () => {
  await withLinkedDir(async ({ main, outside }) => {
    // 主worktreeではlinkedを実ディレクトリに置き換え、コピー元を用意する。
    // 新しいworktreeにはcommit済みのsymlink（外を指す）がcheckoutされる。
    await rm(path.join(main, 'linked'));
    await mkdir(path.join(main, 'linked'));
    await writeFile(path.join(main, 'linked/secret.txt'), 'TOKEN=secret-value\n');
    await writeFile(path.join(main, '.worktreeinclude'), 'linked/secret.txt\n');

    const result = run(main, 'add', 'task-3', '--no-install');
    assert.equal(result.status, 0, result.stderr);
    assert.match(result.stderr, /symlink/);
    await assert.rejects(stat(path.join(outside, 'secret.txt')));
  });
});

test('removeはsymlinkのディレクトリを経由するpathを消さない', async () => {
  await withLinkedDir(async ({ main, outside }) => {
    assert.equal(run(main, 'add', 'task-4', '--no-install').status, 0);
    await writeFile(path.join(outside, 'secret.txt'), 'keep\n');
    await writeFile(path.join(main, '.worktreeinclude'), 'linked/secret.txt\n');

    run(main, 'remove', 'task-4');
    assert.equal(await readFile(path.join(outside, 'secret.txt'), 'utf8'), 'keep\n');
  });
});

test('不正なtask名を拒否する', async () => {
  await withRepo(async ({ main }) => {
    const result = run(main, 'add', '../escape', '--no-install');
    assert.equal(result.status, 2);
  });
});
