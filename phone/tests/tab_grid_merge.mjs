import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const browser = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
const methods = ['shownTabs', 'dragTiles', 'tileSceneMatches', 'liftTile', 'cancelTileTouch', 'trackTileMovement',
  'tileTouch', 'startTileDrag', 'dropTile', 'mergeCandidate', 'hoverTile', 'hubThumbnailRatio',
  'groupTileSelected'].map(name => {
  const start = browser.indexOf('  private ' + name + '(');
  const end = browser.indexOf('\n  }', start);
  assert.ok(start >= 0 && end > start, name);
  return browser.slice(start, end + 4);
});
const code = stripTypeScriptTypes('new class {\n' + methods.join('\n') + '\n}');

function hub(tabs = [{id: 1}, {id: 2}, {id: 3}]) {
  const events = [];
  const page = runInNewContext(code, {
    settingsPageSpring: {}, phoneHaptic() {}, setTimeout: () => 1, clearTimeout() {},
    TouchType: {Down: 'down', Move: 'move', Up: 'up', Cancel: 'cancel'}
  });
  const scroller = {
    getItemRect(index) {
      return {x:16 + 176 * (index % 2), y:8 + 216 * Math.floor(index / 2), width:160, height:200};
    },
    getItemIndex(x, y) {
      return tabs.findIndex((tab, i) => {
        const rect = this.getItemRect(i);
        return x >= rect.x && y >= rect.y && x < rect.x + rect.width && y < rect.y + rect.height;
      });
    }
  };
  Object.assign(page, {
    getUIContext: () => ({
      animateTo: (options, run) => run(),
      px2vp: px => px / 3,
      getComponentUtils: () => ({getRectangleById(id) {
        assert.equal(id, 'phoneTabGrid');
        return {windowOffset:{x:60,y:390}};
      }})
    }),
    hubPrivate:false, groupId:'', tabQuery:'', tabSheet:true, heldTileId:-1, hoveredTileId:-1,
    hubTabs: () => tabs, hubActive: () => 2,
    hubScroller:scroller, groupTabsScroller:scroller, tileDragPreview() {},
    mergeHubTabs: (from, to) => events.push(['merge', from.id, to.id]),
    moveTab: (from, to) => events.push(['move', from.id, to.id]),
    openTileMenu: tab => events.push(['menu', tab.id])
  });
  // ArkUI centers the preview at the pointer, even for a corner grip.
  const point = (dx, dy = 0) => ({x:20 + 96 + dx, y:130 + 108 + dy});
  const start = (x = 43, y = 147) => {
    page.tileTouch(tabs[0], {type:'down', touches:[{windowX:x,windowY:y}]});
    page.startTileDrag(0);
  };
  return {page, events, tabs, start, point};
}

test('merge uses more than half of the preview area in local grid coordinates', () => {
  const {page, events, start, point} = hub();
  start();
  page.hoverTile(point(96));
  assert.equal(page.hoveredTileId, -1); // 80 x 200, exactly 50%.
  page.hoverTile(point(97));
  assert.equal(page.hoveredTileId, 2);
  page.hoverTile(point(110, 60));
  assert.equal(page.hoveredTileId, -1); // diagonal overlap is smaller.
  page.dropTile(0, 1, true, point(176));
  assert.equal(page.hoveredTileId, -1);
  page.dropTile(0, 1, true, point(176));
  assert.deepEqual(events, [['merge',1,2]]);
});

test('drop over a group across rows targets its representative, independent of insertion index', () => {
  for (const incognito of [true, false]) {
    const {page, events, start, point} = hub([{id:1},{id:2},{id:3,group:'g'}]);
    page.hubPrivate = incognito;
    start();
    page.hoverTile(point(0,216));
    assert.equal(page.hoveredTileId, 3);
    page.dropTile(0, 1, true, point(0,216));
    assert.deepEqual(events, [['merge',1,3]]);
  }
});

test('leaving the merge zone preserves reordering, cancel never merges', () => {
  const {page, events, start, point} = hub();
  start();
  page.hoverTile(point(176));
  page.hoverTile();
  assert.equal(page.hoveredTileId, -1);
  page.dropTile(0, 1, true, point(110, 60));
  start();
  page.hoverTile(point(176));
  page.dropTile(0, 1, false, point(176));
  assert.deepEqual(events, [['move',1,2]]);
});

test('pinned, stale, filtered and in-group drags cannot accidentally create a group', () => {
  for (const change of ['pinned', 'stale', 'query', 'group', 'model']) {
    const {page, events, start, point, tabs} = hub();
    if (change === 'pinned') tabs[1].pinned = true;
    if (change === 'group') {
      tabs[0].group = tabs[1].group = page.groupId = 'g';
    }
    start();
    page.hoverTile(point(176));
    if (change === 'stale') tabs[1] = {id:4};
    if (change === 'query') page.tabQuery = 'test';
    if (change === 'model') page.hubPrivate = true;
    page.dropTile(0, 1, true, point(176));
    assert.deepEqual(events, change === 'group' ? [['move',1,2]] : [], change);
  }
});

test('solo, grouped and inactive previews share the same Android aspect ratio policy', () => {
  const {page, tabs} = hub([{id:1,group:'g'}, {id:2,group:'g'}]);
  assert.equal(page.groupTileSelected(tabs[0]),true);
  assert.equal(page.hubThumbnailRatio(),0.85);
  Object.assign(page,{landscape:true,windowWidth:800,windowHeight:480,toolbarTop:() => 24,
    bottomInset:16, toolbarAtBottom:() => false});
  assert.equal(page.hubThumbnailRatio(),800/(480-24-16-56));
  assert.equal((browser.match(/\.aspectRatio\(this\.hubThumbnailRatio\(\)\)/g) || []).length,2);
  assert.match(browser,/thumbnailRatio: this\.hubThumbnailRatio\(\)/);
  assert.match(browser,/i === 3 && members\.length > 4/);
});

test('the overview keeps slots fixed while dragging, the group editor can still reorder live', () => {
  const grid = browser.slice(browser.indexOf("}.id('phoneTabGrid')"));
  assert.match(grid.slice(0,grid.indexOf('.onItemDragStart')), /\.supportAnimation\(false\)/);
  const members = browser.slice(browser.indexOf('Grid(this.groupTabsScroller)'));
  assert.match(members.slice(0,members.indexOf('.onItemDragStart')), /\.supportAnimation\(true\)/);
});

test('corner grips and a diagonal approach still settle on the group under the overlay', () => {
  for (const [x,y] of [[43,147],[190,328],[116,238]]) {
    const {page,events,start,point} = hub([{id:1},{id:2},{id:3},{id:4,group:'g'}]);
    start(x,y);
    for (const dx of [30,94,120,152,176,184,170]) {
      page.hoverTile(point(dx, dx + 40));
      if (dx >= 152) assert.equal(page.hoveredTileId,4);
    }
    page.dropTile(0,3,true,point(176,216));
    assert.deepEqual(events,[['merge',1,4]]);
  }
});

test('release in a grid gap clears the hover without moving the tab to the end', () => {
  const {page,events,start,point} = hub([{id:1},{id:2,group:'g'},{id:3}]);
  start();
  page.hoverTile(point(176));
  assert.equal(page.hoveredTileId,2);
  page.dropTile(0,3,true,point(88));
  assert.equal(page.hoveredTileId,-1);
  assert.deepEqual(events,[]);
});

test('single and grouped cards fade long titles without a moving marquee', () => {
  for (const method of ['tabCardContent', 'groupCardBody']) {
    const start = browser.indexOf('  '+method+'(');
    const body = browser.slice(start,browser.indexOf('\n  }',start));
    assert.match(body, /TextOverflow\.MARQUEE/);
    assert.match(body,/marqueeOptions\(\{ start: false, fadeout: true \}\)/);
  }
});
