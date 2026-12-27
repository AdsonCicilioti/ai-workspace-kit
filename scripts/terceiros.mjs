#!/usr/bin/env node
// Monta as skills de terceiros a partir de terceiros/skills-lock.json (origem e commit, escrito pelo
// CLI skills) e terceiros/adocao.json (estado, exclusões e capa, escrito por nós).
// O original fica intacto em terceiros/.agents/skills; o que se usa sai em pronto/ (leque) e ativas/.
import { copyFileSync, cpSync, existsSync, readFileSync, rmSync } from 'node:fs';
import { dirname, join, resolve, sep } from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const PASTA_DO_ESTADO = { ativa: 'ativas', leque: 'pronto' };

export function montar(origem, destino, { excluir = [], capa } = {}) {
  if (!existsSync(origem)) throw new Error(`origem não existe: ${origem}`);
  rmSync(destino, { recursive: true, force: true });
  cpSync(origem, destino, { recursive: true });
  for (const rel of excluir) {
    const alvo = resolve(destino, rel);
    if (!alvo.startsWith(resolve(destino) + sep)) throw new Error(`exclusão fora da skill: ${rel}`);
    // Exclusão que sumiu quer dizer que o autor mudou a skill: parar e revisar de novo.
    if (!existsSync(alvo)) throw new Error(`exclusão não encontrada em ${destino}: ${rel}`);
    rmSync(alvo, { recursive: true });
  }
  if (capa) copyFileSync(capa, join(destino, 'CAPA.md'));
}

export function gerar(dir) {
  const lock = JSON.parse(readFileSync(join(dir, 'skills-lock.json'), 'utf8')).skills;
  const { skills } = JSON.parse(readFileSync(join(dir, 'adocao.json'), 'utf8'));
  const semVeredito = Object.keys(lock).filter((nome) => !skills[nome]);
  if (semVeredito.length) throw new Error(`no lock sem registro em adocao.json: ${semVeredito.join(', ')}`);

  for (const pasta of Object.values(PASTA_DO_ESTADO)) rmSync(join(dir, pasta), { recursive: true, force: true });
  const geradas = [];
  for (const [nome, s] of Object.entries(skills)) {
    const pasta = PASTA_DO_ESTADO[s.estado];
    if (!pasta) continue; // pendente e referencia não são montadas
    if (!lock[nome]) throw new Error(`${nome} está como "${s.estado}" mas não está no skills-lock.json`);
    montar(join(dir, '.agents', 'skills', nome), join(dir, pasta, nome), {
      excluir: s.excluir,
      capa: s.capa && join(dir, s.capa),
    });
    geradas.push(`${pasta}/${nome}`);
  }
  return geradas;
}

function restaurar(dir) {
  const { cli, skills } = JSON.parse(readFileSync(join(dir, 'adocao.json'), 'utf8'));
  if (!Object.keys(skills).length) return; // nada adotado ainda
  const r = spawnSync(`npx -y ${cli} install --frozen-lockfile -a universal -y`, {
    cwd: dir,
    shell: true,
    stdio: 'inherit',
    env: { ...process.env, DO_NOT_TRACK: '1', DISABLE_TELEMETRY: '1' },
  });
  if (r.status !== 0) throw new Error(`"${cli} install --frozen-lockfile" falhou`);
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const dir = join(dirname(dirname(fileURLToPath(import.meta.url))), 'terceiros');
  if (!process.argv.includes('--offline')) restaurar(dir);
  for (const g of gerar(dir)) console.log(`montada   terceiros/${g}`);
}
