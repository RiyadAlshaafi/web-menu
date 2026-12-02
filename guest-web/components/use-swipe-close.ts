import { useEffect, type RefObject } from "react";

// Pull a bottom sheet down to close it, like a native phone sheet. The pull only starts when the
// sheet is scrolled to its top, so scrolling its content still works. A long pull or a quick
// flick closes it; anything less springs back.

const START_PX = 8;
const CLOSE_PX = 110;
const FLICK_PX_PER_MS = 0.5;
/** A flick still has to travel this far, so a twitch on the content never closes the sheet. */
const FLICK_MIN_PX = 40;
const SLIDE_MS = 200;

type Options = {
  enabled: boolean;
  reduced: boolean;
  /** Called once the sheet has slid away (straight away with reduced motion). */
  onDismiss: () => void;
};

export function useSwipeToClose(
  panelRef: RefObject<HTMLElement | null>,
  backdropRef: RefObject<HTMLElement | null>,
  { enabled, reduced, onDismiss }: Options,
) {
  useEffect(() => {
    const panel = panelRef.current;
    if (!panel || !enabled) return;
    let startY = 0;
    let startTime = 0;
    let offset = 0;
    let dragging = false;
    let tracking = false;
    let timer: ReturnType<typeof setTimeout> | undefined;

    const paint = (y: number, animate: boolean) => {
      const transition = animate ? `transform ${SLIDE_MS}ms cubic-bezier(0.2, 0.8, 0.2, 1)` : "none";
      panel.style.transition = transition;
      panel.style.transform = y > 0 ? `translateY(${y}px)` : "";
      const backdrop = backdropRef.current;
      if (backdrop) {
        backdrop.style.transition = animate ? `opacity ${SLIDE_MS}ms ease-out` : "none";
        backdrop.style.opacity = String(Math.max(0, 1 - y / (panel.offsetHeight || 1)));
      }
    };

    const onStart = (event: TouchEvent) => {
      if (event.touches.length !== 1) return;
      tracking = true;
      dragging = false;
      startY = event.touches[0].clientY;
      startTime = event.timeStamp;
      offset = 0;
    };

    const onMove = (event: TouchEvent) => {
      if (!tracking) return;
      const dy = event.touches[0].clientY - startY;
      if (!dragging) {
        // Only a downward pull from the very top becomes a drag; anything else is a scroll.
        if (dy > START_PX && panel.scrollTop <= 0) {
          dragging = true;
          startY = event.touches[0].clientY;
          startTime = event.timeStamp;
        } else if (Math.abs(dy) > START_PX) {
          tracking = false;
        }
        return;
      }
      event.preventDefault();
      offset = Math.max(0, event.touches[0].clientY - startY);
      paint(offset, false);
    };

    const onEnd = (event: TouchEvent) => {
      if (!dragging) {
        tracking = false;
        return;
      }
      tracking = false;
      dragging = false;
      const speed = offset / Math.max(1, event.timeStamp - startTime);
      const flicked = speed >= FLICK_PX_PER_MS && offset >= FLICK_MIN_PX;
      if (offset < CLOSE_PX && !flicked) {
        paint(0, !reduced);
        return;
      }
      if (reduced) {
        onDismiss();
        return;
      }
      paint(panel.offsetHeight + offset, true);
      timer = setTimeout(onDismiss, SLIDE_MS);
    };

    panel.addEventListener("touchstart", onStart, { passive: true });
    // Not passive: a drag must stop the page behind from scrolling or bouncing.
    panel.addEventListener("touchmove", onMove, { passive: false });
    panel.addEventListener("touchend", onEnd);
    panel.addEventListener("touchcancel", onEnd);
    return () => {
      clearTimeout(timer);
      panel.removeEventListener("touchstart", onStart);
      panel.removeEventListener("touchmove", onMove);
      panel.removeEventListener("touchend", onEnd);
      panel.removeEventListener("touchcancel", onEnd);
    };
  }, [panelRef, backdropRef, enabled, reduced, onDismiss]);
}
