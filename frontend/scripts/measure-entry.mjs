import fs from 'node:fs';
import path from 'node:path';
import { gzipSync } from 'node:zlib';
import ts from 'typescript';

// Static entry dependencies, not every lazy page in the build directory.
const root = path.resolve(process.argv[2] ?? 'dist-v2');
const html = fs.readFileSync(path.join(root, 'index.html'), 'utf8');
const entries = [...html.matchAll(/(?:src|href)="[^"]*\/assets\/([^"?]+\.js)"/g)].map(match => match[1]);
const files = new Map();
function visit(name) {
  if (files.has(name)) return;
  const file = path.join(root, 'assets', name);
  const code = fs.readFileSync(file);
  files.set(name, { file: name, bytes: code.length, gzipBytes: gzipSync(code).length });
  const ast = ts.createSourceFile(name, code.toString(), ts.ScriptTarget.Latest, false, ts.ScriptKind.JS);
  for (const statement of ast.statements) {
    if (!ts.isImportDeclaration(statement) && !ts.isExportDeclaration(statement)) continue;
    const specifier = statement.moduleSpecifier;
    if (specifier && ts.isStringLiteral(specifier) && specifier.text.startsWith('.') && specifier.text.endsWith('.js')) {
      visit(path.posix.normalize(path.posix.join(path.posix.dirname(name), specifier.text)));
    }
  }
}
entries.forEach(visit);
const unwanted = [...files.keys()].filter(name => /^vendor-(charts|pdf|motion|flow|zoom)-/.test(name));
console.log(JSON.stringify({
  description: 'Entry static imports and HTML modulepreloads; gzip estimate, not measured network time',
  files: [...files.values()].sort((a, b) => b.gzipBytes - a.gzipBytes),
  totalBytes: [...files.values()].reduce((sum, file) => sum + file.bytes, 0),
  totalGzipBytes: [...files.values()].reduce((sum, file) => sum + file.gzipBytes, 0),
  unexpectedHeavyEntryFiles: unwanted,
}, null, 2));
if (process.argv.includes('--check') && unwanted.length) process.exitCode = 1;
