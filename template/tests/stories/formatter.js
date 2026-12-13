'use strict';
// Console output for run-tests.sh: one line per scenario (✔ or ✖, feature and scenario name),
// then Cucumber's own summary with the details of anything that failed.
// Quiet (TEST_QUIET=1, which run-tests.sh sets when its output isn't a terminal): no line for
// a passing scenario; the details of anything that failed; then one line of totals, labelled
// with TEST_STAGE ("Stories", "Screens").
// The full story-by-story report goes to tests/out/*.html either way.
const { SummaryFormatter } = require('@cucumber/cucumber');

const MARK = { PASSED: '✔', FAILED: '✖', SKIPPED: '-', PENDING: '?', UNDEFINED: '?', AMBIGUOUS: '✖' };
const secs = t => t.seconds + t.nanos / 1e9;
const QUIET = process.env.TEST_QUIET === '1';

class OneLineFormatter extends SummaryFormatter {
  static documentation = 'One line per scenario, then a summary of failures.';
  constructor(options) {
    super(options);
    const started = new Map();
    options.eventBroadcaster.on('envelope', env => {
      if (env.testCaseStarted) started.set(env.testCaseStarted.id, env.testCaseStarted.timestamp);
      if (!env.testCaseFinished || env.testCaseFinished.willBeRetried) return;
      const id = env.testCaseFinished.testCaseStartedId, a = this.eventDataCollector.getTestCaseAttempt(id);
      const status = a.worstTestStepResult.status, color = this.colorFns.forStatus(status);
      if (QUIET && status === 'PASSED') return;
      const took = secs(env.testCaseFinished.timestamp) - secs(started.get(id));
      this.log(`${color(MARK[status] || '?')} ${a.gherkinDocument.feature.name}: ${a.pickle.name}${took >= 2 ? ` (${took.toFixed(0)} s)` : ''}\n`);
    });
  }
  // Quiet: each failure as its scenario, the step that failed and the error, without the steps
  // that passed or the stack frames.
  logIssues(o) {
    if (!QUIET) return super.logIssues(o);
    const log = this.log, out = [];
    this.log = t => out.push(t);
    try { super.logIssues(o); } finally { this.log = log; }
    const plain = l => l.replace(/\x1b\[[0-9;]*m/g, '');
    this.log(out.join('').split('\n').filter(l => !/^\s+[✔-] /.test(plain(l)) && !/^\s+at /.test(plain(l))).join('\n').replace(/\n{3,}/g, '\n\n'));
  }
  logSummary(duration) {
    if (!QUIET) return super.logSummary(duration);
    const attempts = this.eventDataCollector.getTestCaseAttempts().filter(a => !a.willBeRetried);
    const bad = attempts.filter(a => a.worstTestStepResult.status !== 'PASSED' && a.worstTestStepResult.status !== 'SKIPPED');
    if (bad.length) this.logIssues({ issues: bad, title: 'Failures' });
    const count = {}; for (const a of attempts) { const s = a.worstTestStepResult.status.toLowerCase(); count[s] = (count[s] || 0) + 1; }
    const words = ['passed', 'failed', 'skipped', 'pending', 'undefined', 'ambiguous'].filter(s => count[s]).map(s => `${count[s]} ${s}`);
    const t = duration && duration.seconds != null ? duration.seconds + duration.nanos / 1e9 : 0;
    this.log(`${process.env.TEST_STAGE || 'Stories'}: ${words.join(', ') || 'none ran'} (${t.toFixed(0)} s)\n`);
  }
}
module.exports = OneLineFormatter;
