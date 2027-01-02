import { strict as assert } from 'node:assert';
import { readFileSync } from 'node:fs';
import { stripTypeScriptTypes } from 'node:module';
import { test } from 'node:test';
import { runInNewContext } from 'node:vm';

const browser = readFileSync(new URL('../ets/PhoneBrowser.ets', import.meta.url), 'utf8');
const methods = ['hubHeaderCount', 'shownTabs', 'dragTiles', 'tileSceneMatches', 'liftTile', 'cancelTileTouch', 'trackTileMovement',
  'tileTouch', 'startTileDrag', 'dropTile', 'tileShift', 'hoverTile', 'hubThumbnailRatio',
  'groupTileSelected'].map(name => {
  const start = browser.indexOf('  private ' + name + '(');
  const end = browser.indexOf('\n  }', start);
  assert.ok(start >= 0 && end > start, name);
  return browser.slice(start, end + 4);
});
const code = stripTypeScriptTypes('new class {\n' + methods.join('\n') + '\n}');

function hub(tabs = [{id: 1}, {id: 2}, {id: 3}], columns = 2) {
  const events = [];
  const page = runInNewContext(code, {
    settingsPageSpring: {}, phoneHaptic() {}, setTimeout: () => 1, clearTimeout() {},
    tabColumns: () => Array(columns).fill('1fr').join(' '),
    TouchType: {Down: 'down', Move: 'move', Up: 'up', Cancel: 'cancel'}
  });
  const scroller = {
    currentOffset() { return { yOffset:this.scroll || 0 }; },
    getItemRect(index) {
      return {x:16 + 176 * (index % columns), y:8 + 216 * Math.floor(index / columns), width:160, height:200};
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
        assert.equal(id, page.groupId ? 'phoneGroupGrid' : 'phoneTabGrid');
        return {windowOffset:{x:60,y:390}};
      }})
    }),
    hubPrivate:false, groupId:'', tabQuery:'', tabSheet:true, heldTileId:-1, hoveredTileId:-1,
    hubTabs: () => tabs, hubActive: () => 2,
    hubScroller:scroller, groupTabsScroller:scroller, tileDragPreview(tab, w, x, y) {this.liftOffset = [x, y];},
    mergeHubTabs: (from, to) => events.push(['merge', from.id, to.id]),
    moveTab: (from, to) => events.push(['move', from.id, to.id]),
    openTileMenu: tab => events.push(['menu', tab.id])
  });
  // Points are window coordinates. The grabbed point stays under the pointer.
  const point = (dx, dy = 0) => ({x:20 + 96 + dx, y:130 + 108 + dy});
  const start = (x = 116, y = 238, index = 0) => {
    page.tileTouch(tabs[index], {type:'down', touches:[{windowX:x,windowY:y}]});
    page.startTileDrag(index);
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
  page.hoverTile(point(176));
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

test('leaving the grid clears hover without creating a move on release, cancel never merges', () => {
  const {page, events, start, point} = hub();
  start();
  page.hoverTile(point(176));
  page.hoverTile();
  assert.equal(page.hoveredTileId, -1);
  page.dropTile(0, 1, true, point(110, 60));
  start();
  page.hoverTile(point(176));
  page.dropTile(0, 1, false, point(176));
  assert.deepEqual(events, []);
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
  assert.match(members.slice(0,members.indexOf('.onItemDragStart')), /\.supportAnimation\(false\)/);
});

test('corner grips and a diagonal approach still settle on the group under the overlay', () => {
  for (const [x,y] of [[43,147],[190,328],[116,238]]) {
    const {page,events,start,point} = hub([{id:1},{id:2},{id:3},{id:4,group:'g'}]);
    start(x,y);
    assert.deepEqual(page.liftOffset,[116-x,238-y]);
    for (const dx of [30,94,120,152,170,176]) {
      page.hoverTile({x:x+dx,y:y+dx+40});
      if (dx >= 152) assert.equal(page.hoveredTileId,4);
    }
    page.dropTile(0,3,true,{x:x+176,y:y+216});
    assert.deepEqual(events,[['merge',1,4]]);
  }
});

test('release in a grid gap clears the hover without moving the tab to the end', () => {
  const {page,events,start,point} = hub([{id:1},{id:2,group:'g'},{id:3}]);
  start();
  page.hoverTile(point(176));
  assert.equal(page.hoveredTileId,2);
  page.hoverTile(point(88));
  page.dropTile(0,3,true,point(88));
  assert.equal(page.hoveredTileId,-1);
  assert.deepEqual(events,[]);
});

test('passing the far edge changes a straight drag from merge to reorder and leaves a vacancy', () => {
  for (const dest of [1,2]) {
    const {page,events,start,point,tabs} = hub([{id:1},{id:2,group:'g'},{id:3}]);
    const x=dest===1?176:0;
    const y=dest===2?216:0;
    start();
    page.hoverTile(point(x,y));
    assert.equal(page.hoveredTileId,tabs[dest].id);
    page.hoverTile(point(x*1.25,y*1.25));
    assert.equal(page.hoveredTileId,-1);
    assert.equal(page.reorderTileIndex,dest);
    assert.deepEqual({...page.tileShift(tabs[1])},{x:-176,y:0});
    if (dest===2) assert.deepEqual({...page.tileShift(tabs[2])},{x:176,y:-216});
    page.dropTile(0,tabs.length,true,point(x,y));
    assert.deepEqual(events,[['move',1,tabs[dest].id]]);
    assert.deepEqual({...page.tileShift(tabs[1])},{x:0,y:0});
  }
});

test('a backward drag past a group reorders instead of joining, with no double move on release', () => {
  const {page,events,start,point,tabs} = hub([{id:1,group:'g'},{id:2},{id:3}]);
  start(292,238,1);
  page.hoverTile(point(0));
  assert.equal(page.hoveredTileId,1);
  page.hoverTile(point(-30));
  assert.deepEqual({...page.tileShift(tabs[0])},{x:176,y:0});
  page.dropTile(1,1,true,point(-30));
  assert.deepEqual(events,[['move',2,1]]);
});

test('whole groups can move across rows, or back to the original slot without committing', () => {
  for (const undo of [false,true]) {
    const {page,events,start,point} = hub([{id:1,group:'g'},{id:2},{id:3}]);
    start();
    page.hoverTile(point(0,217));
    assert.equal(page.hoveredTileId,-1);
    assert.equal(page.reorderTileIndex,2);
    if (undo) page.hoverTile(point(0,-1));
    page.dropTile(0,3,true,point(0,undo?0:216));
    assert.deepEqual(events,undo?[]:[['move',1,3]]);
  }
});

test('a gap after a whole row moves to the adjacent group, not to childCount', () => {
  const {page,events,start,point} = hub([{id:1},{id:2,group:'g'},{id:3},{id:4}]);
  start();
  page.hoverTile(point(264));
  page.dropTile(0,4,true,point(264));
  assert.deepEqual(events,[['move',1,2]]);
});

test('wide grids keep a merge target reachable after crossing several displaced cards', () => {
  for (const columns of [3,4]) {
    const cards = Array.from({length:columns},(_,i)=>({id:i+1}));
    cards.at(-1).group='g';
    const {page,events,start,point} = hub(cards,columns);
    start();
    for (let col=1;col<columns-1;col++) {
      page.hoverTile(point(176*col + 40));
      assert.equal(page.reorderTileIndex,col);
    }
    page.hoverTile(point(176*(columns-1)));
    assert.equal(page.hoveredTileId,columns);
    page.dropTile(0,0,true,point(176*(columns-1)));
    assert.deepEqual(events,[['merge',1,columns]]);
  }
});

test('backtracking into a shifted card merges into the card actually under the finger', () => {
  const {page,events,start,point} = hub();
  start();
  page.hoverTile(point(215));
  assert.equal(page.reorderTileIndex,1);
  page.hoverTile(point(0));
  page.dropTile(0,0,true,point(0));
  assert.deepEqual(events,[['merge',1,2]]);
});

test('cancelling or losing a tab after a provisional reorder never commits', () => {
  for (const cancel of [false,true]) {
    const {page,events,start,point,tabs} = hub();
    start();
    page.hoverTile(point(210));
    assert.equal(page.reorderTileIndex,1);
    if (!cancel) tabs.pop();
    page.dropTile(0,1,!cancel,point(210));
    assert.equal(page.reorderTileIndex,-1);
    assert.deepEqual(events,[]);
  }
});

test('single and grouped cards fade long titles without a moving marquee', () => {
  for (const method of ['tabCardContent', 'groupCardBody']) {
    const start = browser.indexOf('  '+method+'(');
    const body = browser.slice(start,browser.indexOf('\n  }',start));
    assert.match(body, /TextOverflow\.MARQUEE/);
    assert.match(body,/marqueeOptions\(\{ start: false, fadeout: true \}\)/);
  }
});

test('the exact same pointer endpoint can reorder or join depending on the original grip', () => {
  for (const [grip,operation] of [[70,'move'],[154,'merge']]) {
    const {page,events,start,point} = hub([{id:1},{id:2,group:'g'}]);
    start(grip,238);
    page.hoverTile(point(176));
    page.dropTile(0,1,true,point(176));
    assert.deepEqual(events,[[operation,1,2]]);
  }
});

test('visual shrink does not delay reordering until the pointer has crossed 60 percent', () => {
  for (const [x,expected] of [[175,'merge'],[176,'merge'],[177,'move']]) {
    const {page,events,start,point} = hub();
    start();
    page.hoverTile(point(x));
    page.dropTile(0,1,true,point(176));
    assert.deepEqual(events,[[expected,1,2]]);
  }
});

test('on release commit only what was highlighted, even if the final pointer position jumps', () => {
  for (const [x,last,expected] of [[164,218,'merge'],[200,0,'move'],[42,176,null]]) {
    const {page,events,start,point} = hub();
    start();
    page.hoverTile(point(x));
    page.dropTile(0,1,true,point(last));
    assert.deepEqual(events,expected ? [[expected,1,2]] : []);
  }
});

test('gaps do not undo a move and scrolling keeps the source anchored at the grip', () => {
  const {page,events,start,point} = hub([{id:1},{id:2},{id:3,group:'g'}]);
  start();
  page.hoverTile(point(200));
  page.hoverTile(point(88));
  assert.equal(page.reorderTileIndex,1);
  page.hoverTile();
  assert.equal(page.reorderTileIndex,1);
  page.hubScroller.scroll=75;
  page.hoverTile(point(0,141));
  page.dropTile(0,1,true,point(0,141));
  assert.deepEqual(events,[['merge',1,3]]);
});

test('choose the intersecting card with the greatest crossed edge, then the closer centre', () => {
  for (const [dx,dy,index] of [[192,103,1],[82,223,2],[184,225,3],[184,120,3]]) {
    const {page,start,point}=hub([{id:1},{id:2},{id:3},{id:4}]);
    start();
    page.hoverTile(point(dx,dy));
    assert.equal(page.reorderTileIndex,index);
    assert.equal(page.hoveredTileId,-1);
  }
});

test('inactive tabs occupy a full first row inside the scrolling hub', () => {
  const grid = browser.slice(browser.indexOf('Grid(this.hubScroller)'), browser.indexOf("}.id('phoneTabGrid')"));
  assert.match(grid, /GridItem\(\) \{ this\.inactiveEntry\(\) \}\s*\.columnStart\(0\)\.columnEnd\(tabColumns[\s\S]*ForEach\(this\.shownTabs/);
  const outer = browser.slice(browser.indexOf('  tabGrid() {'), browser.indexOf('  hubList() {'));
  assert.doesNotMatch(outer, /this\.inactiveEntry\(/);
  const empty = browser.slice(browser.indexOf('  hubList() {'), browser.indexOf('Grid(this.hubScroller)'));
  assert.match(empty, /this\.inactiveEntry\(\)[\s\S]*phone_hub_empty_title/);
  assert.match(browser, /hubScroller\.scrollToIndex\(index \+ this\.hubHeaderCount\(\)/);
  assert.match(browser, /this\.dropTile\(index - header, at - header, ok, e\)/);
  const {page} = hub();
  page.inactiveTabs = [];
  assert.equal(page.hubHeaderCount(), 0);
  page.inactiveTabs = [{id:10}, {id:11}];
  assert.equal(page.hubHeaderCount(), 1);
  for (const key of ['hubPrivate','groupsPane','choosingTabs','tabQuery']) {
    page[key] = key === 'tabQuery' ? 'abc' : true;
    assert.equal(page.hubHeaderCount(), 0);
    page[key] = key === 'tabQuery' ? '' : false;
  }
});

test('drag measures the real grid slot and merges by tab index below the archive row', () => {
  for (const columns of [2,3,4]) {
    const {page, tabs, point, events} = hub(undefined, columns);
    page.inactiveTabs = [{id:10}];
    const header = page.hubHeaderCount();
    const getRect = page.hubScroller.getItemRect;
    page.hubScroller.getItemRect = index => {
      assert.equal(index, 1);
      return getRect(index - header);
    };
    page.tileTouch(tabs[0], {type:'down', touches:[{windowX:116,windowY:238}]});
    page.startTileDrag(0, point(0), header);
    assert.equal(page.draggedTileId, -1);
    page.startTileDrag(1, point(0), header);
    assert.equal(page.dragOrigin, 0);
    page.hoverTile(point(176));
    page.dropTile(1 - header, 2 - header, true, point(176));
    assert.deepEqual(events, [['merge',1,2]]);
  }
});

test('group vacancy survives drop until native tabs arrive without changing the snapshot', () => {
  for (const incognito of [false, true]) {
    const {page, events, start, point, tabs} = hub([1,2,3].map(id => ({id,group:'g'})));
    Object.assign(page, {groupId:'g',hubPrivate:incognito,privateWidget:incognito ? 7 : 0});
    start();
    page.hoverTile(point(172));
    assert.deepEqual({...page.tileShift(tabs[1])}, {x:-172,y:0});
    page.groupTabsScroller.scroll = 60;
    page.hoverTile(point(0,152));
    assert.deepEqual({...page.tileShift(tabs[2])}, {x:172,y:-212});
    page.dropTile(0,1,true,point(0,152));
    assert.deepEqual(events,[['move',1,3]]);
    assert.deepEqual((incognito ? page.privateNativeTabs : page.regularTabs).map(t => t.id),[2,3,1]);
    assert.deepEqual(tabs.map(t => t.id),[1,2,3]);
  }
});
