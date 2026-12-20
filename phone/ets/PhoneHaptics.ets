import { vibrator } from '@kit.SensorServiceKit';

// Use the device's own interaction patterns. Some HarmonyOS devices expose
// only the public generic presets. Cache the capability, never a user setting.
const light = 'haptic.long_press_light';
const medium = 'haptic.long_press_medium';
const available = new Map<string, boolean>();

function supported(id: string): boolean {
  const cached = available.get(id);
  if (cached !== undefined) { return cached; }
  try {
    const result = vibrator.isSupportEffectSync(id);
    available.set(id, result);
    return result;
  } catch (_) {
    return false;
  }
}

// Only for gestures owned by the browser. ArkUI context menus and text fields
// provide their own feedback. Never add a timed buzz or retry after a pulse.
export function phoneHaptic(strength: 'light' | 'medium' = 'medium'): void {
  const subtle = strength === 'light';
  const native = subtle ? light : medium;
  const fallback = subtle ? vibrator.HapticFeedback.EFFECT_SHARP : vibrator.HapticFeedback.EFFECT_HARD;
  const effect = supported(native) ? native : fallback;
  if (effect === fallback && !supported(fallback)) { return; }
  try {
    vibrator.startVibration({ type: 'preset', effectId: effect }, { usage: 'touch' }).catch(() => {});
  } catch (_) {
    // The motor may have become unavailable after the support check.
  }
}
