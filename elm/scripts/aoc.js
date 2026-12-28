// Runs the compiled Elm programs: reads the files and the clock and starts processes, nothing else. Everything about the
// puzzles is in Elm. Start it through the Makefile, which sets the limits of Node's stack and heap.
'use strict';

const { spawn } = require('node:child_process');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const v8 = require('node:v8');

const USAGE = `usage: node <limits> scripts/aoc.js <command>
  solve [day ...]                     answers on the real input, checked against the accepted ones
  solve --startup                     nothing: the start-up alone, for cold measurements
  bench [--no-naive] [day ...]        the warm time of every version, each in a process of its own
  bench --check [day ...]             no timing: only checks that the versions agree
  bench --one <day> <part> <version>  the warm time of one version, in this process
  test [suite]                        every suite of tests/AllTests.elm, each in a process of its own
  test --one <suite>                  one suite, in this process
AOC_PROGRAM is the compiled program, build/aoc.js by default; AOC_DATA the data directory, ../data by default.`;

const ROOT = path.join(__dirname, '..');
const PROGRAM = path.resolve(process.env.AOC_PROGRAM || path.join(ROOT, 'build/aoc.js'));
const TESTS = path.join(ROOT, 'build/tests.js');
const DATA = path.resolve(process.env.AOC_DATA || path.join(ROOT, '../data'));
const SUITE_TIMEOUT_MS = 120_000;

// ---------- data ----------

const readIfPresent = file => (fs.existsSync(file) ? fs.readFileSync(file, 'utf8') : null);
const twoDigits = day => String(day).padStart(2, '0');

// The real input, or null where it is missing or blank (inputs are gitignored).
function realInput(day) {
  const text = readIfPresent(path.join(DATA, 'inputs', `${twoDigits(day)}.txt`));
  return text && text.trim() ? text : null;
}

// The accepted answer from answers.txt (`NN P answer`), or null.
function acceptedAnswer(day, part) {
  const start = `${twoDigits(day)} ${part} `;
  const line = (readIfPresent(path.join(DATA, 'answers.txt')) || '').split('\n').find(line => line.startsWith(start));
  return line ? line.slice(start.length).trimEnd() : null;
}

// A wrong path must not silently skip the checks.
function requireData() {
  if (!fs.existsSync(path.join(DATA, 'examples'))) fail(`no examples in ${DATA}; set AOC_DATA`);
}

function examples() {
  requireData();
  const directory = path.join(DATA, 'examples');
  const names = fs.readdirSync(directory).filter(name => name.endsWith('.txt'));
  return names.map(name => [name, fs.readFileSync(path.join(directory, name), 'utf8')]);
}

const benchInput = part =>
  realInput(part.day) ?? fs.readFileSync(path.join(DATA, 'examples', part.example), 'utf8');

// ---------- Elm ----------

// Starts a program and returns `ask(port, value)`, which gives its reply and the milliseconds of the computation. Elm
// computes inside `send`, but may hold the reply back until a timer, so only `send` is timed. A crash in Elm is an exception
// out of `send`: it becomes the reply `{ crash }`, and the program starts afresh.
function start(file, name, flags) {
  if (!fs.existsSync(file)) fail(`${file} is missing; run make`);
  const program = require(file).Elm[name];
  let app;
  let receive;
  const restart = () => {
    app = program.init({ flags });
    app.ports.reply.subscribe(value => receive(value));
  };
  restart();
  return (port, value) =>
    new Promise(resolve => {
      let ms;
      const begin = performance.now();
      receive = reply => setImmediate(() => resolve({ reply, ms }));
      try {
        app.ports[port].send(value);
        ms = performance.now() - begin;
      } catch (error) {
        restart();
        resolve({ reply: { crash: String(error.message).slice(0, 200) }, ms: performance.now() - begin });
      }
    });
}

const startSolutions = () => start(PROGRAM, 'Main', null);

const askVersion = (ask, part, version, input, calls = 1) =>
  ask('solve', { day: part.day, part: part.part, version, input, calls });

const describe = reply => reply.answer ?? reply.error ?? `crash: ${reply.crash}`;
const same = (a, b) => a.crash === undefined && a.answer === b.answer && a.error === b.error && b.crash === undefined;
const UNSUPPORTED = 'unsupported input';
const NO_ANSWER = 'no answer';

// The parts of these days, or of all; a day that does not exist or is not solved is an error.
async function selectParts(ask, days) {
  const { reply: parts } = await ask('listVersions', null);
  const known = new Set(parts.map(part => String(part.day)));
  for (const day of days) if (!known.has(day)) fail(`no day ${day}\n${USAGE}`);
  return days.length ? parts.filter(part => days.includes(String(part.day))) : parts;
}

// ---------- commands ----------

// Prints each part's answer, whether it is the accepted one, and the time of this first call.
async function solve(days) {
  requireData();
  const ask = startSolutions();
  let succeeded = true;
  for (const part of await selectParts(ask, days)) {
    const label = `day ${part.day} part ${part.part}`;
    const input = realInput(part.day);
    if (input === null) {
      console.log(`${label}: the input is missing`);
      continue;
    }
    const { reply, ms } = await askVersion(ask, part, 'reference', input);
    const accepted = acceptedAnswer(part.day, part.part);
    let status;
    if (reply.answer === undefined) status = `✗ ${describe(reply)}`;
    else if (accepted === null) status = `${reply.answer}  (no accepted answer)`;
    else status = `${reply.answer}  ${reply.answer === accepted ? '✓ accepted' : '✗ not the accepted answer'}`;
    succeeded &&= !status.includes('✗');
    console.log(`${label}: ${status}  (${ms.toFixed(2)} ms)`);
  }
  return succeeded;
}

// Every version must answer like the reference; only a naive one may refuse the input, which is then said. An example may
// have no answer, as that of day 6 for part two, but the real input must have one.
async function benchCheck(days) {
  requireData();
  const ask = startSolutions();
  let succeeded = true;
  for (const part of await selectParts(ask, days)) {
    const input = benchInput(part);
    const { reply: wanted } = await askVersion(ask, part, 'reference', input);
    const mayLackAnswer = realInput(part.day) === null && wanted.error === NO_ANSWER;
    const notes = [];
    for (const version of part.versions) {
      const { reply } = await askVersion(ask, part, version, input);
      if (version === 'naive' && reply.error === UNSUPPORTED) notes.push('naive refuses the input');
      else if (mayLackAnswer && same(reply, wanted)) notes.push(`${version} ok: the example has no answer`);
      // Without the answers: this may be the real input.
      else if (reply.answer === undefined || !same(reply, wanted)) notes.push(`✗ ${version} ${reply.answer === undefined ? describe(reply) : 'gives another answer'}`);
      else notes.push(`${version} ok`);
    }
    succeeded &&= !notes.some(note => note.startsWith('✗'));
    console.log(`day ${part.day} part ${part.part}: ${notes.join(', ')}`);
  }
  return succeeded;
}

async function bench(days, skip) {
  requireData();
  const parts = await selectParts(startSolutions(), days);
  console.log(environment());
  let succeeded = true;
  for (const part of parts) {
    for (const version of part.versions.filter(version => version !== skip)) {
      const { code, output } = await runItself(['bench', '--one', String(part.day), String(part.part), version]);
      process.stdout.write(output);
      succeeded &&= code === 0;
    }
  }
  console.log(environment());
  return succeeded;
}

const environment = () =>
  `node ${process.versions.node}, V8 ${process.versions.v8}, ${process.execArgv.join(' ')}, heap limit ` +
  `${Math.round(v8.getHeapStatistics().heap_size_limit / 2 ** 20)} MB, ${path.basename(PROGRAM)}, ` +
  `load ${os.loadavg().map(load => load.toFixed(2)).join(' ')}`;

// V8 compiles hot code while it runs, so the call first repeats in rounds of half a second until five in a row agree within
// 3 % (20 s at most). Then the measurement of every port: the median of 21 samples of at least 10 ms, 5 samples for calls
// over 100 ms.
async function benchOne(day, partNumber, version) {
  const ask = startSolutions();
  const part = (await selectParts(ask, [day])).find(part => String(part.part) === partNumber);
  if (!part || !part.versions.includes(version)) fail(`no such version\n${USAGE}`);
  const label = `day ${day} part ${partNumber} ${version}`;
  const input = benchInput(part);

  const first = await askVersion(ask, part, version, input);
  if (first.reply.answer === undefined) {
    console.log(`${label}: ${describe(first.reply)}`);
    const isRefusal = version === 'naive' && first.reply.error === UNSUPPORTED;
    return isRefusal || (realInput(part.day) === null && first.reply.error === NO_ANSWER);
  }
  const timeCalls = async calls => (await askVersion(ask, part, version, input, calls)).ms;

  const warmUpBegin = performance.now();
  const rounds = [];
  let perCall = first.ms;
  let steady = false;
  while (!steady && performance.now() - warmUpBegin < 20_000) {
    const calls = Math.max(1, Math.round(500 / perCall));
    perCall = (await timeCalls(calls)) / calls;
    rounds.push(perCall);
    const last = rounds.slice(-5);
    steady = last.length === 5 && Math.max(...last) <= Math.min(...last) * 1.03;
  }
  const warmUp = (performance.now() - warmUpBegin) / 1000;

  const samples = [];
  const wanted = perCall > 100 ? 5 : 21;
  let calls = Math.max(1, Math.ceil(10 / perCall));
  const cpuBegin = process.cpuUsage();
  const begin = performance.now();
  while (samples.length < wanted) {
    const ms = await timeCalls(calls);
    if (ms < 10) calls = Math.ceil(calls * 1.2);
    else samples.push(ms / calls);
  }
  const elapsed = performance.now() - begin;
  const cpu = process.cpuUsage(cpuBegin);
  const median = samples.sort((a, b) => a - b)[samples.length >> 1];
  console.log(
    `${label}: ${duration(median)}  (first call ${duration(first.ms)}, warm-up ${warmUp.toFixed(1)} s` +
      `${steady ? '' : ' NOT STEADY'}, processor ${((cpu.user + cpu.system) / 1000 / elapsed).toFixed(2)})`,
  );
  return true;
}

function duration(ms) {
  if (ms >= 1000) return `${(ms / 1000).toFixed(2)} s`;
  return ms >= 1 ? `${ms.toFixed(2)} ms` : `${(ms * 1000).toFixed(2)} µs`;
}

// Runs the suites, a few at a time; a suite that hangs or fills the heap fails alone and by its name.
async function test(suites) {
  const { reply: known } = await start(TESTS, 'Runner', examples())('listSuites', null);
  for (const suite of suites) if (!known.includes(suite)) fail(`no suite ${suite}; there are ${known.join(', ')}`);
  const queue = suites.length ? [...suites] : [...known];
  let succeeded = true;
  const work = async () => {
    for (let suite = queue.shift(); suite; suite = queue.shift()) {
      const { code, output } = await runItself(['test', '--one', suite], SUITE_TIMEOUT_MS);
      process.stdout.write(output);
      if (code !== 0) console.log(`✗ ${suite} failed`);
      succeeded &&= code === 0;
    }
  };
  await Promise.all(Array.from({ length: Math.min(4, os.availableParallelism()) }, work));
  return succeeded;
}

async function testOne(suite) {
  const begin = performance.now();
  const { reply } = await start(TESTS, 'Runner', examples())('runSuite', suite);
  const tests = reply.crash ? [{ name: 'suite', failures: [`crash: ${reply.crash}`] }] : reply;
  const day = /^day(\d\d)$/.exec(suite);
  if (day) tests.push(...(await testAcceptedAnswers(String(Number(day[1])))));
  const failed = tests.filter(test => test.failures.length > 0);
  for (const test of failed) for (const failure of test.failures) console.log(`✗ ${suite} > ${test.name}: ${failure}`);
  const skipped = tests.filter(test => test.skipped).map(test => `, skipped: ${test.name}`);
  const passed = tests.length - failed.length - skipped.length;
  console.log(`${suite}: ${passed} passed, ${failed.length} failed${skipped.join('')} (${((performance.now() - begin) / 1000).toFixed(1)} s)`);
  return failed.length === 0 && passed > 0;
}

// Every version gives the accepted answer on the real input, or it is a naive one that refuses it. The messages show neither.
async function testAcceptedAnswers(day) {
  const ask = startSolutions();
  const tests = [];
  for (const part of await selectParts(ask, [day])) {
    const name = `accepted answer of part ${part.part}`;
    const input = realInput(part.day);
    const accepted = acceptedAnswer(part.day, part.part);
    if (input === null || accepted === null) {
      tests.push({ name, failures: [], skipped: true });
      continue;
    }
    for (const version of part.versions) {
      const { reply } = await askVersion(ask, part, version, input);
      const fine = reply.answer === accepted || (version === 'naive' && reply.error === UNSUPPORTED);
      const problem = reply.answer === undefined ? describe(reply) : 'not the accepted answer';
      tests.push({ name: `${name}, ${version}`, failures: fine ? [] : [problem] });
    }
  }
  return tests;
}

// ---------- processes ----------

// This script again with the same limits, and with its output collected.
function runItself(args, timeout = 0) {
  return new Promise(resolve => {
    const child = spawn(process.execPath, [...process.execArgv, __filename, ...args], { timeout, killSignal: 'SIGKILL' });
    let output = '';
    child.stdout.on('data', data => (output += data));
    child.stderr.on('data', data => (output += data));
    child.on('close', (code, signal) => {
      if (signal) output += `${args.join(' ')}: stopped by ${signal}\n`;
      resolve({ code: code ?? 1, output });
    });
  });
}

function fail(message) {
  console.error(message);
  process.exit(2);
}

function run([command, ...rest]) {
  const [option, ...values] = rest;
  switch (`${command} ${option?.startsWith('--') ? option : ''}`.trim()) {
    case 'solve':
      return solve(rest);
    case 'solve --startup':
      startSolutions();
      return true;
    case 'bench':
      return bench(rest, null);
    case 'bench --no-naive':
      return bench(values, 'naive');
    case 'bench --check':
      return benchCheck(values);
    case 'bench --one':
      return benchOne(...values);
    case 'test':
      return test(rest);
    case 'test --one':
      return testOne(...values);
    default:
      return fail(USAGE);
  }
}

if (!process.execArgv.some(flag => flag.startsWith('--stack-size='))) fail('start it through the Makefile, which sets the limits');
Promise.resolve(run(process.argv.slice(2))).then(succeeded => process.exit(succeeded ? 0 : 1));
