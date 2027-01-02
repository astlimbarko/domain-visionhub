export function installMobileZoomGuard() {
  if (navigator.maxTouchPoints === 0) return

  type Tap = { target: EventTarget | null; x: number; y: number; time: number }
  let start: Tap | null = null
  let previous: Tap | null = null

  function prevent(event: Event) {
    if (event.cancelable) event.preventDefault()
  }

  function touchStart(event: TouchEvent) {
    if (event.touches.length !== 1) {
      start = null
      previous = null
      if (event.touches.length > 1) prevent(event)
      return
    }
    const touch = event.touches[0]
    start = { target: event.target, x: touch.clientX, y: touch.clientY, time: event.timeStamp }
  }

  function touchMove(event: TouchEvent) {
    if (event.touches.length > 1) {
      start = null
      previous = null
      prevent(event)
    }
  }

  function touchEnd(event: TouchEvent) {
    const origin = start
    start = null
    const touch = event.changedTouches[0]
    if (!origin || !touch || event.touches.length || event.timeStamp - origin.time > 300
        || Math.hypot(touch.clientX - origin.x, touch.clientY - origin.y) > 12) {
      previous = null
      return
    }
    const tap = { target: origin.target, x: touch.clientX, y: touch.clientY, time: event.timeStamp }
    if (previous && tap.target === previous.target && tap.time - previous.time < 300
        && Math.hypot(tap.x - previous.x, tap.y - previous.y) < 24) {
      prevent(event)
      previous = null
    } else {
      previous = tap
    }
  }

  const options = { capture: true, passive: false }
  document.addEventListener('touchstart', touchStart, options)
  document.addEventListener('touchmove', touchMove, options)
  document.addEventListener('touchend', touchEnd, options)
  document.addEventListener('touchcancel', () => { start = null; previous = null }, { capture: true })

  // Safari también entrega el gesto de escala como un evento propio.
  const mobilePointer = window.matchMedia('(pointer: coarse)')
  const preventMobileGesture = (event: Event) => {
    if (mobilePointer.matches) prevent(event)
  }
  document.addEventListener('gesturestart', preventMobileGesture, options)
  document.addEventListener('gesturechange', preventMobileGesture, options)
  document.addEventListener('wheel', event => {
    if (event.ctrlKey && mobilePointer.matches) prevent(event)
  }, options)
}
