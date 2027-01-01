export const prefersCalm = () => window.matchMedia("(prefers-reduced-motion: reduce)").matches;

/** Calls `draw` with eased progress from 0 to 1, or once with 1 under reduced motion. Returns a cancel function. */
export function tween(ms: number, draw: (progress: number) => void): () => void {
  if (prefersCalm()) {
    draw(1);
    return () => {};
  }
  const started = performance.now();
  let frame = requestAnimationFrame(function step(time) {
    const progress = Math.min(1, Math.max(0, (time - started) / ms));
    draw(1 - (1 - progress) ** 3);
    if (progress < 1) frame = requestAnimationFrame(step);
  });
  // Browsers pause frames in a background tab, so always land on the final value.
  const settle = setTimeout(() => { cancelAnimationFrame(frame); draw(1); }, ms + 60);
  return () => { cancelAnimationFrame(frame); clearTimeout(settle); };
}
