import { camera, cameraPicker } from '@kit.CameraKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { uniformTypeDescriptor } from '@kit.ArkData';

export interface PhoneUploadResult {
  documents: boolean;
  uris: string[];
}

export function uploadMediaTypes(accept: string[]): string[] {
  const media: string[] = [];
  if (!accept.length) { return ['image/*', 'video/*']; }
  for (const entry of accept) {
    for (const item of entry.toLowerCase().split(',')) {
      let mime = item.trim();
      if (!mime || mime === '*/*') { return ['image/*', 'video/*']; }
      if (mime.startsWith('.')) {
        try {
          const id = uniformTypeDescriptor.getUniformDataTypeByFilenameExtension(mime);
          mime = uniformTypeDescriptor.getTypeDescriptor(id)?.mimeTypes?.[0] || '';
        } catch { continue; }
      }
      if (/^(image|video)\//.test(mime) && !media.includes(mime)) { media.push(mime); }
    }
  }
  return media;
}

export async function pickPhoneUpload(ui: UIContext, context: Context, media: string[], multiple: boolean,
  capture: boolean, documents: () => Promise<string[]>): Promise<PhoneUploadResult> {
  const images = media.some((type: string) => type.startsWith('image/'));
  const videos = media.some((type: string) => type.startsWith('video/'));
  const cameraTypes: cameraPicker.PickerMediaType[] = [];
  if (images) { cameraTypes.push(cameraPicker.PickerMediaType.PHOTO); }
  if (videos) { cameraTypes.push(cameraPicker.PickerMediaType.VIDEO); }
  const choice = capture ? 1 : (await ui.getPromptAction().showActionMenu({
    title: '选择上传方式',
    buttons: [
      { text: '图库', color: $r('sys.color.font_primary') },
      { text: '拍照或录像', color: $r('sys.color.font_primary') },
      { text: '文件', color: $r('sys.color.font_primary') }
    ]
  })).index;
  if (choice === 2) { return { documents: true, uris: await documents() }; }
  if (choice === 1) {
    const result = await cameraPicker.pick(context, cameraTypes, { cameraPosition: camera.CameraPosition.CAMERA_POSITION_BACK });
    return { documents: false, uris: result.resultCode === 0 && result.resultUri ? [result.resultUri] : [] };
  }
  const options = new photoAccessHelper.PhotoSelectOptions();
  options.MIMEType = images && videos ? photoAccessHelper.PhotoViewMIMETypes.IMAGE_VIDEO_TYPE :
    images ? photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE : photoAccessHelper.PhotoViewMIMETypes.VIDEO_TYPE;
  options.maxSelectNumber = multiple ? 500 : 1;
  if (media.length <= 10 && media.every((type: string) => !type.endsWith('/*'))) {
    options.mimeTypeFilter = { mimeTypeArray: media };
  }
  const gallery = await new photoAccessHelper.PhotoViewPicker().select(options);
  return { documents: false, uris: gallery.photoUris };
}
