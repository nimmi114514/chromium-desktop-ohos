import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';

const read = name => readFileSync(new URL('../ets/' + name + '.ets', import.meta.url), 'utf8');
const rules = read('PhoneSiteSettings');
const sites = read('PhonePrivacy');

function instance(source, names) {
  const methods = names.map(name => {
    const begin = source.indexOf('  private ' + name + '(');
    assert.ok(begin >= 0);
    return source.slice(begin, source.indexOf('\n  }', begin) + 4);
  });
  return Function('return ' + stripTypeScriptTypes('new class {\n' + methods.join('\n') + '\n}'))();
}

const location = {category:'location',primary:'https://a.example',secondary:'*',
  editable:true,allowed:true,canAllow:true,value:1,precise:false};

test('accuracy follows refreshed rule data without collapsing the editor', () => {
  const view = instance(rules, ['ruleKey','currentRule','setPrecision','choose']);
  const changes = [];
  view.change = (...args) => changes.push(args);
  view.rules = [location];
  view.selected = view.ruleKey(location);
  view.setPrecision(location,true);
  const updated = {...location,precise:true};
  view.rules = [updated];
  assert.equal(view.selected,view.ruleKey(updated));
  assert.equal(view.currentRule(location),updated);
  view.setPrecision(location,true);
  view.setPrecision(location,false);
  assert.deepEqual(changes,[[location,1,true],[updated,1,false]]);
  view.choose(location,2);
  assert.equal(view.selected,'');
  assert.equal(changes.at(-1)[0],updated);
});

test('accuracy ignores a removed, blocked, managed or replaced rule', () => {
  const view = instance(rules, ['ruleKey','currentRule','setPrecision']);
  view.change = () => assert.fail('stale rule changed');
  for (const diff of [{allowed:false},{editable:false},{canAllow:false},{primary:'https://b.example'},
                      {secondary:'https://c.example'},{category:'camera'},{precise:undefined}]) {
    view.rules = [{...location,...diff}];
    view.setPrecision(location,true);
  }
  view.rules = [];
  view.setPrecision(location,true);
});

test('site detail resolves the current host after a permission refresh', () => {
  const page = instance(sites,['detailSite']);
  page.host = 'a.example';
  page.items = [{host:page.host,rules:[location]}];
  assert.equal(page.detailSite().rules[0].precise,false);
  page.items = [{host:'b.example',rules:[]},{host:page.host,rules:[{...location,precise:true}]}];
  assert.equal(page.detailSite().rules[0].precise,true);
  page.items = [];
  assert.equal(page.detailSite(),undefined);
  assert.doesNotMatch(sites,/\(item:SiteData\) => JSON\.stringify\(item\)/);
});
