import BinaryBitmap from '@zxing/library/esm/core/BinaryBitmap'
import RGBLuminanceSource from '@zxing/library/esm/core/RGBLuminanceSource'
import GlobalHistogramBinarizer from '@zxing/library/esm/core/common/GlobalHistogramBinarizer'
import EAN13Reader from '@zxing/library/esm/core/oned/EAN13Reader'

// Sample horizontal lines across the guide. Keep the horizontal resolution
// of the bars while limiting the number of pixels read back on a phone.
export function createReader() {
  const reader = new EAN13Reader()
  const canvas = document.createElement('canvas')
  canvas.height = 32
  const ctx = canvas.getContext('2d', { willReadFrequently: true })
  if (!ctx) throw Error('Cannot read camera frames.')
  return (video: HTMLVideoElement) => {
    const width = Math.min(video.videoWidth, Math.floor(video.videoHeight * 1.5))
    const height = Math.floor(width / 2)
    if (!height || video.readyState < 2) return
    const pixels = Math.min(width, 1200)
    if (canvas.width !== pixels) canvas.width = pixels
    ctx.drawImage(
      video,
      (video.videoWidth - width) / 2,
      (video.videoHeight - height) / 2,
      width,
      height,
      0,
      0,
      pixels,
      canvas.height,
    )
    const { data } = ctx.getImageData(0, 0, pixels, canvas.height)
    const source = new RGBLuminanceSource(new Int32Array(data.buffer), pixels, canvas.height)
    try {
      // The EAN-13 reader also checks the final digit.
      return reader.decode(new BinaryBitmap(new GlobalHistogramBinarizer(source))).getText()
    } catch {
      // Most frames have no complete, readable barcode yet.
      return
    }
  }
}
