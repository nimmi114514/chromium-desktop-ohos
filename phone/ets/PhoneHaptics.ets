import { vibrator } from '@kit.SensorServiceKit';

// Only for gestures implemented by the browser. ArkUI menus, text fields and
// sliders have their own haptics. Use the touch channel so system policy wins.
export function phoneHaptic(tick: boolean = false): void {
  try {
    const effect = tick ? vibrator.HapticFeedback.EFFECT_SOFT : vibrator.HapticFeedback.EFFECT_HARD;
    vibrator.startVibration({ type: 'preset', effectId: effect }, { usage: 'touch' })
      .catch(() => {}); // No timed fallback on devices without the preset.
  } catch {
    // A device without a vibrator must still finish the gesture.
  }
}
