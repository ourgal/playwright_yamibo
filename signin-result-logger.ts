import fs from 'fs';
import path from 'path';
import type { Reporter, TestCase, TestResult } from 'patchright/types/testReporter';

// Appends to the same log run-signin.bat maintains, so daily results live in one file.
const logPath = path.join(import.meta.dirname, 'signin.log');

export default class SigninResultLogger implements Reporter {
  private readonly pending = new Map<string, string>();

  onTestEnd(test: TestCase, result: TestResult): void {
    if (test.location.file.endsWith('.setup.ts')) {
      return;
    }

    const when = new Date(result.startTime).toISOString().replace('T', ' ').slice(0, 19);
    const file = path.basename(test.location.file);
    const site = file.replace(/\.spec\.ts$/, '');
    const parent = test.parent?.title === file ? '' : test.parent?.title;
    const name = [parent, test.title].filter(Boolean).join(' › ');
    const detail = result.error?.message?.split('\n')[0];
    // A later retry overwrites the earlier attempt: the log keeps the final result only.
    this.pending.set(test.id, `${when} [RESULT] ${site} ${name} ${result.status.toUpperCase()}${detail ? ` — ${detail}` : ''}\n`);
  }

  onEnd(): void {
    for (const line of this.pending.values()) {
      fs.appendFileSync(logPath, line);
    }
    this.pending.clear();
  }
}
