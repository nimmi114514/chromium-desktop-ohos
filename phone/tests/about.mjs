import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const source = readFileSync(new URL('../ets/PhoneAbout.ets', import.meta.url), 'utf8');
const logic = source.slice(source.indexOf('const repository'), source.indexOf('@Component')).replace('export ', '');
const methods = source.split('export struct PhoneAppVersion {')[1].split('  build()')[0];
const create = Function('http', stripTypeScriptTypes(logic + '\nclass Version {\n' +
  methods.slice(methods.indexOf('  private request')) + '\n}') + '\nreturn { Version, availableVersion };');
const { availableVersion } = create({});
const project = 'https://github.com/nimmi114514/chromium-desktop-ohos';
const release = (tag, fields = {}) => JSON.stringify({
  tag_name: tag, prerelease: false, draft: false,
  assets: [{name: 'Chromium_phone_unsigned.hap', state: 'uploaded'}], ...fields
});

test('compares release components numerically and never offers a downgrade', () => {
  for (const [installed, tag, expected] of [
    ['1.1.4', 'v1.1.3', ''], ['1.1.4_dev', 'v1.1.4', ''], ['1.1.4', '1.1.5', '1.1.5'],
    ['1.1.9', 'v1.1.10', '1.1.10'], ['1.10.0', 'v1.9.11', ''], ['1.20.0', 'v2.0.0', '2.0.0']
  ]) assert.equal(availableVersion(installed, release(tag)), expected);
});

test('invalid metadata, drafts, previews and incomplete phone releases cannot become updates', () => {
  for (const body of ['null', '{}', 'offline', release('v1.1.5-rc'), release('v1.2.3/other'),
    release('v1.2.3', {draft: true}), release('v1.2.3', {prerelease: true}),
    release('v1.2.3', {assets: [{name: 'Chromium_desktop_unsigned.hap', state: 'uploaded'}]}),
    release('v1.2.3', {assets: [{name: 'Chromium_phone_unsigned.hap', state: 'starter'}]})]) {
    assert.throws(() => availableVersion('1.1.4', body));
  }
  assert.throws(() => availableVersion('unknown', release('v1.2.3')));
});

function setup() {
  const requests = [], links = [];
  const { Version } = create({
    HttpDataType: { STRING: 0 },
    createHttp() {
      const req = {
        destroyed: 0,
        request(url, opts) {
          req.url = url;
          req.opts = opts;
          return new Promise((resolve, reject) => Object.assign(req, {resolve, reject}));
        },
        destroy() { req.destroyed++; }
      };
      requests.push(req);
      return req;
    }
  });
  const page = Object.assign(new Version(), {detail: '1.1.4', link: url => links.push(url)});
  return { page, requests, links };
}

test('check only on About entry, deduplicate taps and retry failure without auto-opening a website', async () => {
  const { page, requests, links } = setup();
  assert.equal(requests.length, 0);
  page.aboutToAppear();
  page.tap();
  page.check();
  assert.equal(requests.length, 1);
  assert.equal(requests[0].url, 'https://api.github.com/repos/nimmi114514/chromium-desktop-ohos/releases/latest');
  assert.equal(requests[0].opts.maxRedirects, 0);
  assert.equal(requests[0].opts.usingCache, false);
  assert.match(page.message(), /正在检查/);
  requests[0].resolve({responseCode: 403, result: '{}'});
  await Promise.resolve();
  assert.match(page.message(), /重试/);
  page.tap();
  requests[1].resolve({responseCode: 200, result: release('v1.1.4')});
  await Promise.resolve();
  assert.match(page.message(), /已是最新版本/);
  page.tap();
  requests[2].resolve({responseCode: 200, result: release('v1.2.3', {html_url: 'https://example.invalid'})});
  await Promise.resolve();
  assert.match(page.message(), /1\.2\.3/);
  assert.deepEqual(links, []);
  page.tap();
  assert.deepEqual(links, [project + '/releases/latest']);
  assert.deepEqual(requests.map(req => req.destroyed), [1, 1, 1]);
});

test('leaving the page cancels the request and late results cannot overwrite a new visit', async () => {
  for (const late of ['resolve', 'reject']) {
    const { page, requests } = setup();
    page.aboutToAppear();
    page.aboutToDisappear();
    assert.equal(requests[0].destroyed, 1);
    page.aboutToAppear();
    requests[0][late]({responseCode: 200, result: release('v2.0.0')});
    await Promise.resolve();
    assert.equal(page.status, 'checking');
    requests[1].reject(new Error('offline'));
    await Promise.resolve();
    assert.equal(page.status, 'failed');
    assert.deepEqual(requests.map(req => req.destroyed), [1, 1]);
  }
});

test('the Chrome activity arc grows, contracts and stops scheduling frames after removal', () => {
  const spinner = source.split('struct UpdateThrobber {')[1].split('  build()')[0];
  const frames = [], arcs = [];
  let now = 0;
  const Throbber = Function('Date', 'PhoneMotionFrame', stripTypeScriptTypes(
    'class Throbber {\n' + spinner.slice(spinner.indexOf('  private spin(')) + '\n}') +
    '\nreturn Throbber;')({now: () => now}, class { constructor(draw) { this.draw = draw; } });
  const control = Object.assign(new Throbber(), {
    getUIContext: () => ({postFrameCallback: frame => frames.push(frame)}),
    easing: {interpolate: t => t},
    canvas: {clearRect(){}, beginPath(){}, stroke(){}, arc(x, y, radius, start, end) { arcs.push(end - start); }}
  });
  control.spin();
  for (now of [0, 666.5, 1332, 1333]) frames.shift().draw();
  assert.ok(arcs[0] < .1 && Math.abs(arcs[1] - 1.5 * Math.PI) < .001 && arcs[2] < .1 && arcs[3] < .1);
  control.aboutToDisappear();
  frames.shift().draw();
  assert.equal(arcs.length, 4);
  assert.equal(frames.length, 0);
});
