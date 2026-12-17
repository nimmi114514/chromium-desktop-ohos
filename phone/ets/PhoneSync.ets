// Match Android IdentityErrorCardViewBinder and SyncErrorMessage. The numbers
// are Chromium's persisted SyncService::UserActionableError values.
export interface SyncIssue {
  title: string;
  message: string;
  button: string;
  card: string;
  cardButton: string;
  action: string;
}

const verify = '请验证是您本人在操作';
const dataMessage = '请继续使用您的 Google 账号中的 Chromium 数据';
const dataCard = '如要将 Chromium 数据保存在您的 Google 账号中并使用这些数据，';

export function syncIssue(error: number): SyncIssue | undefined {
  switch (error) {
    case 1: // SIGN_IN_NEEDS_UPDATE
    case 4: // NEEDS_TRUSTED_VAULT_KEY_FOR_EVERYTHING
      return { title: verify, message: dataMessage, button: '验证',
        card: dataCard + verify, cardButton: verify, action: 'resolve' };
    case 2: // NEEDS_PASSPHRASE
      return { title: '请输入口令', message: dataMessage, button: '输入',
        card: dataCard + '请输入您的口令', cardButton: '输入口令', action: 'passphrase' };
    case 3: // NEEDS_TRUSTED_VAULT_KEY_FOR_PASSWORDS
      return { title: '获取您的所有密码', message: '请验证您的身份，以便在此设备上获取您的所有密码', button: '获取',
        card: '如要将密码保存在您的 Google 账号中并使用这些密码，' + verify, cardButton: verify, action: 'resolve' };
    case 5: // TRUSTED_VAULT_RECOVERABILITY_DEGRADED_FOR_PASSWORDS
      return { title: verify, message: '请确保您可以一直使用 Google 账号的密码', button: '验证',
        card: '为了确保您可以一直使用 Google 账号中的密码，' + verify, cardButton: verify, action: 'resolve' };
    case 6: // TRUSTED_VAULT_RECOVERABILITY_DEGRADED_FOR_EVERYTHING
      return { title: verify, message: '请确保您可以一直使用 Google 账号中的 Chromium 数据', button: '验证',
        card: dataCard + verify, cardButton: verify, action: 'resolve' };
    case 10: // NEEDS_CLIENT_UPGRADE
      return { title: '更新 Chromium', message: dataMessage, button: '更新',
        card: dataCard + '请更新 Chromium', cardButton: '更新', action: 'upgrade' };
    case 11: // BOOKMARKS_LIMIT_EXCEEDED
      return { title: '部分书签未保存', message: '如需将书签保存在您的账号中，请删除未使用的书签', button: '了解详情',
        card: '如需将书签保存在您的账号中，请删除未使用的书签', cardButton: '了解详情', action: 'resolve' };
    default:
      return undefined;
  }
}

// SyncErrorMessageImpressionTracker persists a single timestamp per browser.
// Only in-page messages are rate limited. Settings always shows the live error.
export function syncMessageDue(lastShown: number, now: number): boolean {
  return lastShown <= 0 || now < lastShown || now - lastShown >= 24 * 60 * 60 * 1000;
}

// Download status describes the encrypted Sync records. Device enrollment
// can still require a Google Password Manager PIN on the next WebAuthn call.
export function passkeySyncSummary(status?: string, ready?: boolean): string {
  switch (status) {
    case 'signedOut': return '登录 Google 账号即可同步通行密钥';
    case 'off': return '如要同步通行密钥，请开启“密码和通行密钥”';
    case 'disabled': return '通行密钥同步不可用';
    case 'reauth': return '请重新登录以继续同步通行密钥';
    case 'error': return '通行密钥同步遇到问题，请检查账号设置';
    case 'starting': return '正在同步通行密钥…';
    case 'active':
      return ready === false ? '通行密钥同步已开启，首次使用时可能需要验证身份' : '通行密钥同步已开启';
    default: return '正在检查通行密钥同步状态…';
  }
}
