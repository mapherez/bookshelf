import { useEffect, useEffectEvent, useLayoutEffect, useRef, useState } from 'react'
import { flushSync } from 'react-dom'
import { trackSwipe } from './swipe'

const mobile = matchMedia('(width < 660px)')
const reduced = matchMedia('(prefers-reduced-motion: reduce)')

export function useSheet(close: () => void) {
  const ref = useRef<HTMLDialogElement>(null)
  const heading = useRef<HTMLHeadingElement>(null)
  const [expanded, setExpanded] = useState(false)
  const dismiss = useEffectEvent(close)

  useLayoutEffect(() => {
    const dialog = ref.current!
    // Start on the title rather than the first action. Tab still reaches every control.
    heading.current!.autofocus = mobile.matches
    dialog.showModal()
    if (mobile.matches) heading.current!.focus({ preventScroll: true })
    return () => dialog.close()
  }, [])

  useEffect(() => {
    const dialog = ref.current!
    let closing: Animation | undefined
    const detach = trackSwipe(dialog, 'y', (target, _, direction) => {
      if (
        !mobile.matches ||
        closing ||
        target === dialog ||
        target.closest('input, textarea, select, label, a, video, button:not(.sheetGrip)')
      )
        return
      // The pinned header always works. In the body, give scrolling priority.
      if (
        !target.closest('.drawerHead') &&
        (dialog.scrollTop > 0 ||
          (direction < 0 && (expanded || dialog.scrollHeight > dialog.clientHeight)))
      )
        return
      const height = dialog.offsetHeight
      dialog.classList.add('dragging')
      return {
        move(dy) {
          dialog.style.setProperty('--stretch', Math.max(height, height - dy) + 'px')
          dialog.style.transform = 'translateY(' + Math.max(0, dy) + 'px)'
        },
        end(dy, ms) {
          const down = dy > Math.min(110, height * 0.28) || (dy > 50 && ms < 230)
          const offset = dialog.style.transform
          dialog.classList.remove('dragging')
          dialog.style.removeProperty('--stretch')
          dialog.style.removeProperty('transform')
          if (down && !reduced.matches) {
            closing = dialog.animate([{ transform: offset }, { transform: 'translateY(105%)' }], {
              duration: 160,
              easing: 'ease-out',
            })
            closing.onfinish = () => {
              closing = undefined
              // Unmount before the browser paints the sheet at its resting position again.
              flushSync(dismiss)
            }
          } else if (down) dismiss()
          else if (dy < -40) setExpanded(true)
          else if (dy > 40) setExpanded(false)
        },
      }
    })
    return () => {
      detach()
      closing?.cancel()
    }
  }, [expanded])
  return { ref, heading, expanded, toggle: () => setExpanded(!expanded) }
}
