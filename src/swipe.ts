type Drag = {
  move?: (distance: number) => void
  end: (distance: number, elapsed: number) => void
}

// Decide the axis once, after a small dead zone. Only block native scrolling
// once a gesture is actually ours. A second finger or interruption cancels it.
export function trackSwipe(
  element: HTMLElement,
  axis: 'x' | 'y',
  start: (target: Element, x: number, direction: number) => Drag | undefined,
) {
  let origin: Touch | undefined
  let drag: Drag | undefined
  let time = 0
  function cancel() {
    drag?.end(0, 0)
    drag = undefined
    origin = undefined
  }
  function down(e: TouchEvent) {
    cancel()
    if (e.touches.length !== 1) return
    origin = e.touches[0]
    time = e.timeStamp
  }
  function move(e: TouchEvent) {
    if (!origin) return
    if (e.touches.length !== 1 || !(e.target instanceof Element)) return cancel()
    const dx = e.touches[0].clientX - origin.clientX
    const dy = e.touches[0].clientY - origin.clientY
    const [main, cross] = axis === 'x' ? [dx, dy] : [dy, dx]
    if (!drag) {
      if (Math.max(Math.abs(main), Math.abs(cross)) < 7) return
      if (Math.abs(main) < Math.abs(cross) * 1.2) return cancel()
      drag = start(e.target, origin.clientX, Math.sign(main))
      if (!drag) return cancel()
    }
    e.preventDefault()
    drag.move?.(main)
  }
  function up(e: TouchEvent) {
    if (drag && origin) {
      e.preventDefault()
      const touch = e.changedTouches[0]
      drag.end(
        axis === 'x' ? touch.clientX - origin.clientX : touch.clientY - origin.clientY,
        e.timeStamp - time,
      )
    }
    origin = undefined
    drag = undefined
  }
  element.addEventListener('touchstart', down, { passive: true })
  element.addEventListener('touchmove', move, { passive: false })
  element.addEventListener('touchend', up, { passive: false })
  element.addEventListener('touchcancel', cancel)
  return () => {
    element.removeEventListener('touchstart', down)
    element.removeEventListener('touchmove', move)
    element.removeEventListener('touchend', up)
    element.removeEventListener('touchcancel', cancel)
    cancel()
  }
}

export function swipeMenu(
  shell: HTMLElement,
  rail: HTMLElement,
  open: boolean,
  toggle: (open: boolean) => void,
) {
  return trackSwipe(shell, 'x', (target, x, direction) => {
    if (open ? direction > 0 : direction < 0 || x > 36) return
    if (!open && target.closest('input, textarea, select, .feature, .deck')) return
    const rack = target.closest('.rack')
    if (rack && rack.scrollLeft > 1) return
    const width = rail.getBoundingClientRect().width
    shell.classList.add('sliding')
    return {
      move(dx) {
        const progress = (open ? 1 : 0) + dx / width
        shell.style.setProperty('--reveal', String(Math.max(0, Math.min(1, progress))))
      },
      end(dx, ms) {
        shell.classList.remove('sliding')
        shell.style.removeProperty('--reveal')
        const distance = open ? -dx : dx
        if (distance > width * 0.32 || (distance > 38 && ms < 230)) toggle(!open)
      },
    }
  })
}
