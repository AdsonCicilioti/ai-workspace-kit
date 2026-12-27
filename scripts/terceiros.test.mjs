import assert from 'node:assert/strict';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { test } from 'node:test';
import { gerar, montar } from './terceiros.mjs';

function projeto(lock, adocao) {
  const dir = mkdtempSync(join(tmpdir(), 'terceiros-'));
  for (const nome of Object.keys(lock)) {
    mkdirSync(join(dir, '.agents', 'skills', nome, 'scripts'), { recursive: true });
    writeFileSync(join(dir, '.agents', 'skills', nome, 'SKILL.md'), `# ${nome}`);
    writeFileSync(join(dir, '.agents', 'skills', nome, 'scripts', 'install.mjs'), 'x');
  }
  mkdirSync(join(dir, 'capas'));
  writeFileSync(join(dir, 'capas', 'a.md'), 'capa da a');
  writeFileSync(join(dir, 'skills-lock.json'), JSON.stringify({ version: 2, skills: lock }));
  writeFileSync(join(dir, 'adocao.json'), JSON.stringify({ cli: 'skills@0', skills: adocao }));
  return dir;
}

test('monta cada estado na sua pasta, com exclusão e capa, sem tocar no original', () => {
  const dir = projeto(
    { a: {}, b: {}, c: {} },
    {
      a: { estado: 'leque', excluir: ['scripts/install.mjs'], capa: 'capas/a.md' },
      b: { estado: 'ativa' },
      c: { estado: 'pendente' },
      d: { estado: 'referencia' },
    },
  );
  assert.deepEqual(gerar(dir), ['pronto/a', 'ativas/b']);
  assert.ok(existsSync(join(dir, 'pronto', 'a', 'SKILL.md')));
  assert.ok(!existsSync(join(dir, 'pronto', 'a', 'scripts', 'install.mjs')));
  assert.equal(readFileSync(join(dir, 'pronto', 'a', 'CAPA.md'), 'utf8'), 'capa da a');
  assert.ok(existsSync(join(dir, 'ativas', 'b', 'scripts', 'install.mjs')));
  assert.ok(!existsSync(join(dir, 'pronto', 'c')) && !existsSync(join(dir, 'ativas', 'c')));
  assert.ok(existsSync(join(dir, '.agents', 'skills', 'a', 'scripts', 'install.mjs')));
});

test('skill que deixou de ser do leque some da pasta gerada', () => {
  const dir = projeto({ a: {} }, { a: { estado: 'leque' } });
  gerar(dir);
  writeFileSync(join(dir, 'adocao.json'), JSON.stringify({ skills: { a: { estado: 'pendente' } } }));
  gerar(dir);
  assert.ok(!existsSync(join(dir, 'pronto', 'a')));
});

test('recusa o que está no lock sem veredito', () => {
  const dir = projeto({ a: {}, intrusa: {} }, { a: { estado: 'leque' } });
  assert.throws(() => gerar(dir), /intrusa/);
});

test('recusa skill em uso que não está no lock', () => {
  const dir = projeto({}, { a: { estado: 'ativa' } });
  assert.throws(() => gerar(dir), /não está no skills-lock/);
});

test('recusa exclusão que sai da pasta da skill ou que não existe mais', () => {
  const dir = projeto({ a: {} }, {});
  const origem = join(dir, '.agents', 'skills', 'a');
  assert.throws(() => montar(origem, join(dir, 'x'), { excluir: ['../../capas'] }), /fora da skill/);
  assert.throws(() => montar(origem, join(dir, 'y'), { excluir: ['sumiu.md'] }), /não encontrada/);
  assert.ok(existsSync(join(dir, 'capas', 'a.md')));
});
