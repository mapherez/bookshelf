import { imageData, maxImageBytes } from './storage.ts'

export async function fetchCover(input: string, signal: AbortSignal) {
  const url = URL.parse(input.trim())
  if (!url || !['https:', 'http:'].includes(url.protocol) || url.username || url.password)
    throw Error('Enter a direct HTTP or HTTPS image URL.')
  const response = await fetch(url, {
    signal,
    credentials: 'omit',
    referrerPolicy: 'no-referrer',
  })
  if (!response.ok || !response.body)
    throw Error('Could not download this image. Check the URL and try again.')
  const type = response.headers.get('Content-Type')?.split(';')[0].trim().toLowerCase() ?? ''
  const reader = response.body.getReader()
  const chunks: BlobPart[] = []
  let length = 0
  // Bound streamed responses even if Content-Length is absent or inaccurate.
  for (;;) {
    const { value, done } = await reader.read()
    if (done) break
    length += value.byteLength
    if (length > maxImageBytes) {
      void reader.cancel()
      throw Error('Choose an image up to 10 MB.')
    }
    chunks.push(value)
  }
  return new Blob(chunks, { type })
}

export async function decodeCover(blob: Blob) {
  const data = await imageData(blob)
  const img = new Image()
  img.src = data
  try {
    await img.decode()
  } catch {
    throw Error('This image could not be opened. Try a different cover.')
  }
  return data
}
