import { PhoneColors } from './PhoneThemeColors';
import { abilityAccessCtrl, common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { audio } from '@kit.AudioKit';
import { speechRecognizer } from '@kit.CoreSpeechKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { camera, cameraPicker } from '@kit.CameraKit';

export interface HomeProvider {
  google: boolean;
  hasLogo: boolean;
  site: string;
  images: boolean;
  aiLabel?: string;
  aiIcon?: string;
}

export interface HomeSearchRequest {
  provider: string;
  tab: number;
  query?: string;
  jpeg?: string;
  width?: number;
  height?: number;
}

export type ImageSourceKind = 'camera' | 'gallery' | 'file';

export async function pickSearchImage(context: common.UIAbilityContext, kind: ImageSourceKind): Promise<string> {
  if (kind === 'camera') {
    const result = await cameraPicker.pick(context, [cameraPicker.PickerMediaType.PHOTO],
      { cameraPosition: camera.CameraPosition.CAMERA_POSITION_BACK });
    return result.resultCode === 0 ? result.resultUri || '' : '';
  }
  if (kind === 'gallery') {
    const result = await new photoAccessHelper.PhotoViewPicker().select({
      MIMEType: photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE, maxSelectNumber: 1
    });
    return result.photoUris[0] || '';
  }
  const options = new picker.DocumentSelectOptions();
  options.maxSelectNumber = 1;
  options.fileSuffixFilters = ['图片|.jpg,.jpeg,.png,.webp,.heic,.heif,.gif,.bmp'];
  const files = await new picker.DocumentViewPicker(context).select(options);
  return files[0] || '';
}

// Only the re-encoded preview goes to the browser when the user submits.
export async function prepareSearchImage(uri: string, provider: string, tab: number): Promise<HomeSearchRequest> {
  const file = await fileIo.open(uri, fileIo.OpenMode.READ_ONLY);
  let source: image.ImageSource | undefined;
  let preview: image.PixelMap | undefined;
  const packer = image.createImagePacker();
  try {
    source = image.createImageSource(file.fd);
    const size = (await source.getImageInfo()).size;
    const ratio = Math.min(1, 1280 / Math.max(size.width, size.height));
    const width = Math.max(1, Math.round(size.width * ratio));
    const height = Math.max(1, Math.round(size.height * ratio));
    preview = await source.createPixelMap({ desiredSize: { width, height } });
    const data = await packer.packToData(preview, { format: 'image/jpeg', quality: 86 });
    const jpeg = await new util.Base64Helper().encodeToString(new Uint8Array(data));
    return { provider, tab, jpeg, width, height };
  } finally {
    await fileIo.close(file);
    await source?.release();
    await preview?.release();
    await packer.release();
  }
}

export async function allowVoiceSearch(context: common.UIAbilityContext): Promise<boolean> {
  const result = await abilityAccessCtrl.createAtManager().requestPermissionsFromUser(context,
    ['ohos.permission.MICROPHONE']);
  return result.authResults[0] === 0;
}

// Each panel owns one offline recognition session. Closing the panel or
// backgrounding the ability releases the microphone even during startup.
@Component
export struct PhoneVoiceSearch {
  @Consume('phoneColors') colors: PhoneColors;
  submit: (text: string) => void = () => {};
  cancel: () => void = () => {};
  private engine?: speechRecognizer.SpeechRecognitionEngine;
  private recorder?: audio.AudioCapturer;
  private session: string = Date.now().toString();
  private closed: boolean = false;
  private finishing: boolean = false;
  private timeout: number = -1;
  private frame: Uint8Array = new Uint8Array(640);
  private used: number = 0;
  @State private listening: boolean = false;
  @State private transcript: string = '';
  @State private error: string = '';

  aboutToAppear(): void {
    this.timeout = setTimeout(() => this.fail(), 10000);
    this.start();
  }

  aboutToDisappear(): void { this.close(); }

  private async start(): Promise<void> {
    try {
      const engine = await speechRecognizer.createEngine({ language: 'zh-CN', online: 1 });
      if (this.closed) { engine.shutdown(); return; }
      this.engine = engine;
      const recorder = await audio.createAudioCapturer({
        streamInfo: { samplingRate: audio.AudioSamplingRate.SAMPLE_RATE_16000,
          channels: audio.AudioChannel.CHANNEL_1, sampleFormat: audio.AudioSampleFormat.SAMPLE_FORMAT_S16LE,
          encodingType: audio.AudioEncodingType.ENCODING_TYPE_RAW },
        capturerInfo: { source: audio.SourceType.SOURCE_TYPE_VOICE_RECOGNITION, capturerFlags: 0 }
      });
      if (this.closed) { await recorder.release(); return; }
      this.recorder = recorder;
      recorder.on('readData', (data: ArrayBuffer) => this.write(data));
      const listener: speechRecognizer.RecognitionListener = {
        onStart: () => {
          if (this.closed) { return; }
          recorder.start().then(() => {
            if (this.closed) { return; }
            this.listening = true;
            clearTimeout(this.timeout);
            this.timeout = setTimeout(() => this.finish(), 15000);
          }).catch(() => this.fail());
        },
        onEvent: () => {},
        onResult: (_id: string, result: speechRecognizer.SpeechRecognitionResult) => {
          if (this.closed) { return; }
          if (result.result) { this.transcript = result.result.trim(); }
          if (result.isLast || result.isFinal) { this.complete(); }
        },
        onComplete: () => this.complete(),
        onError: () => this.fail()
      };
      engine.setListener(listener);
      engine.startListening({ sessionId: this.session,
        audioInfo: { audioType: 'pcm', sampleRate: 16000, soundChannel: 1, sampleBit: 16 } });
    } catch { this.fail(); }
  }

  private write(data: ArrayBuffer): void {
    if (this.closed || this.finishing) { return; }
    const input = new Uint8Array(data);
    // AudioCapturer buffer boundaries need not align with CoreSpeech's 20 ms frames.
    let offset = 0;
    while (offset < input.length) {
      const length = Math.min(input.length - offset, this.frame.length - this.used);
      this.frame.set(input.subarray(offset, offset + length), this.used);
      this.used += length;
      offset += length;
      if (this.used === this.frame.length) {
        try { this.engine?.writeAudio(this.session, this.frame); } catch { this.fail(); return; }
        this.used = 0;
      }
    }
  }

  private releaseRecorder(): void {
    const recorder = this.recorder;
    this.recorder = undefined;
    if (recorder) {
      try { recorder.off('readData'); } catch {}
      recorder.release().catch(() => {});
    }
  }

  private finish(): void {
    if (this.closed || this.finishing || !this.listening) { return; }
    this.finishing = true;
    this.listening = false;
    clearTimeout(this.timeout);
    this.timeout = setTimeout(() => this.complete(), 2000);
    this.releaseRecorder();
    try { this.engine?.finish(this.session); } catch { this.fail(); }
  }

  private complete(): void {
    if (this.closed) { return; }
    this.close();
    if (this.transcript) { this.submit(this.transcript); }
    else { this.error = '没有听清，请重试'; }
  }

  private fail(): void {
    if (this.closed) { return; }
    this.close();
    this.error = '语音搜索暂时不可用';
  }

  private close(): void {
    if (this.closed) { return; }
    this.closed = true;
    this.listening = false;
    clearTimeout(this.timeout);
    this.releaseRecorder();
    try { this.engine?.cancel(this.session); } catch {}
    try { this.engine?.shutdown(); } catch {}
    this.engine = undefined;
  }

  build() {
    Stack() {
      Column().width('100%').height('100%').backgroundColor('#66000000')
        .onClick(() => { this.close(); this.cancel(); })
      Column({ space: 18 }) {
        Text(this.error || this.transcript || (this.listening ? '请说话' : '正在识别…'))
          .fontSize(20).fontColor(this.colors.ink).maxLines(4)
        Button({ type: ButtonType.Circle }) {
          Image($r('app.media.phone_permission_microphone')).width(32).height(32).fillColor(Color.White)
        }.width(64).height(64).backgroundColor('#1A73E8').enabled(this.listening)
          .accessibilityText('结束语音输入').onClick(() => this.finish())
        Button(this.error ? '关闭' : '取消').backgroundColor(Color.Transparent)
          .fontColor(this.colors.accent).onClick(() => { this.close(); this.cancel(); })
      }.width('88%').constraintSize({ maxWidth: 400 }).padding(24).borderRadius(28)
        .backgroundColor(this.colors.module)
    }.width('100%').height('100%')
  }
}
