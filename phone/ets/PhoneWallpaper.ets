import { fileIo } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { http } from '@kit.NetworkKit';
import { packedWallpaper, wallpaperSampleSize, wallpaperThumbnail } from './PhoneThemeColors';

// Request an explicit row stride. Hardware-backed PixelMaps can align rows
// differently from the packed buffer returned by readPixelsToBuffer.
export async function wallpaperPixels(map: image.PixelMap): Promise<Uint8Array> {
  const size = map.getImageInfoSync().size;
  if (size.width < 1 || size.height < 1 || size.width > 100 || size.height > 100) {
    throw new Error('Invalid theme sample size');
  }
  const stride = size.width * 4;
  const pixels = new ArrayBuffer(stride * size.height);
  // ImageKit readPixels always outputs BGRA, including on RGBA devices.
  await map.readPixels({ pixels, offset: 0, stride, region: { x: 0, y: 0, size } });
  return packedWallpaper(new Uint8Array(pixels), size.width, size.height, stride, true);
}

async function decodeSample(source: image.ImageSource): Promise<Uint8Array> {
  let map: image.PixelMap | undefined;
  try {
    const size = (await source.getImageInfo()).size;
    map = await source.createPixelMap({
      desiredSize: wallpaperSampleSize(size.width, size.height),
      desiredDynamicRange: image.DecodingDynamicRange.SDR,
      desiredPixelFormat: image.PixelMapFormat.RGBA_8888
    });
    return await wallpaperPixels(map);
  } finally {
    try { await map?.release(); } finally { await source.release(); }
  }
}

// Decode the app's copy of a photo. No temporary picker grant is needed when
// repairing a missing palette after restart. Never send local images over HTTP.
export async function samplePhoto(path: string): Promise<Uint8Array> {
  const file = await fileIo.open(path, fileIo.OpenMode.READ_ONLY);
  try {
    return await decodeSample(image.createImageSource(file.fd));
  } finally {
    await fileIo.close(file);
  }
}

// Only fetch a small rendition of the selected Google backdrop on cache miss.
// This works while the home page is covered or not mounted.
export async function sampleBackdrop(source: string): Promise<Uint8Array> {
  const thumbnail = wallpaperThumbnail(source);
  if (!thumbnail) { throw new Error('No theme thumbnail'); }
  const request = http.createHttp();
  try {
    const reply = await request.request(thumbnail, {
      expectDataType: http.HttpDataType.ARRAY_BUFFER,
      maxLimit: 512 * 1024, connectTimeout: 4000, readTimeout: 4000
    });
    if (reply.responseCode !== 200 || !(reply.result instanceof ArrayBuffer)) {
      throw new Error('Theme thumbnail unavailable');
    }
    return await decodeSample(image.createImageSource(reply.result));
  } finally {
    request.destroy();
  }
}
