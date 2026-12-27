import type { PhoneTab } from './PhoneTabStrip';

// Android 158 TabArchiveSettings. 'Never' disables both switches without
// replacing their saved values. The expiry period starts at archival.
export interface InactiveSettings {
  days: number;
  duplicates: boolean;
  autoClose: boolean;
}

const DAY_MS = 24 * 60 * 60 * 1000;
const ARCHIVE_LIMIT = 150;
const AUTO_CLOSE_DAYS = 90;

export function defaultInactiveSettings(tablet: boolean = false): InactiveSettings {
  return { days: 21, duplicates: !tablet, autoClose: false };
}

function validTime(time: number, now: number): boolean {
  return Number.isFinite(time) && time > 0 && time <= now;
}

function enabled(days: number): boolean {
  return days === 7 || days === 14 || days === 21;
}

function regular(tab: PhoneTab): boolean {
  return !tab.privateTab && !tab.archivedAt;
}

// TabArchiverImpl.isUserActive excludes the selected tab. A cold launch that
// commits the selected page must not make a long-dormant session look active.
export function shouldSkipStartupArchive(tabs: PhoneTab[], activeId: number, days: number, now: number): boolean {
  if (!enabled(days) || !Number.isFinite(now)) { return true; }
  return !tabs.some((tab: PhoneTab) => {
    const committed = tab.lastNavigationCommitted || 0;
    return regular(tab) && tab.id !== activeId && validTime(committed, now) && now - committed < days * DAY_MS;
  });
}

// Reserve a group's entire size on its first eligible member. Never split a
// group at the per-pass limit, even when a snapshot interleaves its members.
function wholeGroups(tabs: PhoneTab[], eligible: (tab: PhoneTab) => boolean, limit: number): number[] {
  const blocked = new Set<string>();
  const sizes = new Map<string, number>();
  const matches: PhoneTab[] = [];
  for (const tab of tabs) {
    if (tab.group) { sizes.set(tab.group, (sizes.get(tab.group) || 0) + 1); }
    if (tab.canArchive === true && !tab.privateTab && !tab.pinned && eligible(tab)) {
      matches.push(tab);
    } else if (tab.group) {
      blocked.add(tab.group);
    }
  }
  const ids: number[] = [];
  let remaining = limit;
  for (const tab of matches) {
    if (tab.group) {
      if (blocked.has(tab.group)) { continue; }
      const size = sizes.get(tab.group) || 0;
      if (size > remaining) {
        blocked.add(tab.group);
        continue;
      }
      remaining -= size;
      sizes.delete(tab.group);
    } else if (remaining > 0) {
      remaining--;
    } else {
      continue;
    }
    ids.push(tab.id);
  }
  return ids;
}

// TabArchiverImpl.getTabsToArchive compares canonical URLs, not titles or
// display hosts. A duplicate must be strictly older than an ungrouped copy.
export function inactiveCandidates(tabs: PhoneTab[], activeId: number, days: number,
  duplicates: boolean, now: number): number[] {
  if (!enabled(days) || !Number.isFinite(now) || activeId < 0 ||
      !tabs.some((tab: PhoneTab) => tab.id === activeId && regular(tab))) { return []; }

  const newest = new Map<string, number>();
  if (duplicates) {
    for (const tab of tabs) {
      const time = tab.lastActive || 0;
      if (regular(tab) && !tab.group && tab.url && validTime(time, now) && time > (newest.get(tab.url) || 0)) {
        newest.set(tab.url, time);
      }
    }
  }
  return wholeGroups(tabs, (tab: PhoneTab) => {
    const time = tab.lastActive || 0;
    if (tab.id === activeId || !regular(tab) || !validTime(time, now)) { return false; }
    return now - time >= days * DAY_MS || (!tab.group && (newest.get(tab.url) || 0) > time);
  }, ARCHIVE_LIMIT);
}

export function expiredInactive(tabs: PhoneTab[], autoClose: boolean, now: number): number[] {
  if (!autoClose || !Number.isFinite(now)) { return []; }
  return wholeGroups(tabs, (tab: PhoneTab) => {
    const archived = tab.archivedAt || 0;
    return validTime(archived, now) && now - archived >= AUTO_CLOSE_DAYS * DAY_MS;
  }, tabs.length);
}
