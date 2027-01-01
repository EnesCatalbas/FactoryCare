// Development-only command; not part of the app. See docs/demo-data.md.
//   node demo-seed/run.mjs            shows what would be created, no connection
//   node demo-seed/run.mjs --check    only signs in and reports missing/wrong accounts
//   node demo-seed/run.mjs --seed     creates missing demo records, then verifies
//   node demo-seed/run.mjs --verify   only reads and verifies
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { createInterface } from 'node:readline';
import { fileURLToPath } from 'node:url';
import { ACCOUNTS, EXPECTED } from './data.mjs';
import { accountReport, openSession, seed, signInProblem, verify } from './seed.mjs';

const path = (p) => fileURLToPath(new URL(p, import.meta.url));
const mode = process.argv[2];

function ask(question, { hidden = false } = {}) {
  const rl = createInterface({ input: process.stdin, output: process.stdout, terminal: true });
  return new Promise((resolve) => {
    // Backspace redraws the input line, so a hidden prompt gets its own line.
    if (hidden) console.log(question);
    rl.question(hidden ? '' : question, (answer) => { rl.close(); if (hidden) process.stdout.write('\n'); resolve(answer); });
    if (hidden) rl._writeToOutput = () => {}; // typed characters are never shown
  });
}

function loadConfig() {
  const file = path('../../android/app/google-services.json');
  if (!existsSync(file)) throw new Error('android/app/google-services.json bulunamadı (docs/firebase-setup.md, 1. bölüm).');
  const g = JSON.parse(readFileSync(file, 'utf8'));
  return { projectId: g.project_info.project_id, apiKey: g.client[0].api_key[0].current_key };
}

/// E-mails are asked once and kept in accounts.local.json (ignored by git).
async function loadEmails() {
  const file = path('./accounts.local.json');
  const emails = existsSync(file) ? JSON.parse(readFileSync(file, 'utf8')) : {};
  const missing = Object.keys(ACCOUNTS).filter((k) => !emails[k] || emails[k].endsWith('@example.com'));
  if (!missing.length) return emails;
  console.log('Hesap e-postaları (yalnız bu bilgisayarda, git dışında saklanır):');
  for (const key of missing) {
    emails[key] = (await ask(`  ${key} (${ACCOUNTS[key]}): `)).trim();
    if (!emails[key].includes('@')) throw new Error(`${key} için geçerli bir e-posta girilmedi. Dosya kaydedilmedi.`);
  }
  writeFileSync(file, `${JSON.stringify(emails, null, 2)}\n`);
  return emails;
}

async function main() {
  if (!['--check', '--seed', '--verify'].includes(mode)) {
    console.log('Oluşturulacak demo kayıtları (yalnız eksik olanlar yazılır):');
    console.table(EXPECTED);
    console.log('Hesapları denetlemek için --check, yazmak için --seed, kayıtları denetlemek için --verify kullanın.');
    return;
  }
  if (!process.stdin.isTTY) throw new Error('Bu komut parola sorduğu için bir terminalde çalıştırılmalıdır.');
  const config = loadConfig();
  const emails = await loadEmails();
  console.log(`Firebase projesi: ${config.projectId}`);
  if (mode === '--seed') {
    const typed = await ask('Bu projeye demo verisi yazılacak. Onaylamak için proje kimliğini yazın: ');
    if (typed.trim() !== config.projectId) { console.log('Onaylanmadı, hiçbir şey yazılmadı.'); return; }
  }
  const sessions = {};
  const failed = {};
  try {
    console.log('Parolalar ekranda görünmez ve kaydedilmez. Hesap henüz yoksa Enter ile geçin.');
    for (const key of Object.keys(ACCOUNTS)) {
      // A mistyped password is asked again instead of restarting all accounts.
      for (let tries = 3; tries > 0 && !sessions[key]; tries--) {
        const password = await ask(`${key} (${emails[key]}) parolası: `, { hidden: true });
        if (!password) { failed[key] ??= 'parola girilmedi (hesap yok?)'; break; }
        try {
          sessions[key] = await openSession(config, key, emails[key], password);
        } catch (e) {
          failed[key] = signInProblem(e);
          if (!failed[key]) throw e;
          console.log(`  ${failed[key]}.${tries > 1 ? ' Yeniden deneyin veya Enter ile geçin.' : ''}`);
        }
      }
    }
    const report = await accountReport(sessions, failed);
    console.table(report.map((r) => ({ ...r, sorun: r.sorun || 'uygun' })));
    const bad = report.filter((r) => r.sorun).length;
    if (bad) throw new Error(`${bad} hesap hazır değil. Hiçbir kayıt yazılmadı.`);
    if (mode === '--check') { console.log('Yedi hesap da hazır. Hiçbir kayıt yazılmadı.'); return; }
    if (mode === '--seed') {
      const r = await seed(sessions, (what) => console.log(`+ ${what}`));
      console.log('Yeni oluşturulan:', r.created, '\nZaten var, dokunulmadı:', r.skipped);
      for (const note of r.notes) console.log(`! ${note}`);
    }
    const v = await verify(sessions);
    console.table(v.counts);
    console.table(v.dashboards);
    if (v.problems.length) throw new Error(`Doğrulama başarısız:\n- ${v.problems.join('\n- ')}`);
    console.log('Doğrulama başarılı: kayıtlar, referanslar, stok bakiyeleri ve rol kapsamları tutarlı.');
  } finally {
    for (const x of Object.values(sessions)) await x.close();
  }
}

main().then(() => process.exit(0), (e) => {
  console.error(e.code ? `${e.code}: ${e.message}` : e.message);
  process.exit(1);
});
