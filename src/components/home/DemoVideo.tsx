"use client";

import { useEffect, useRef, useState } from "react";
import { prefersCalm } from "./tween";

export function DemoVideo() {
  const video = useRef<HTMLVideoElement>(null);
  const stopped = useRef(false);
  const [playing, setPlaying] = useState(false);

  useEffect(() => {
    const element = video.current;
    if (!element) return;
    stopped.current = prefersCalm();
    const observer = new IntersectionObserver(([entry]) => {
      if (entry.isIntersecting && !stopped.current) void element.play().catch(() => {});
      else if (!entry.isIntersecting) element.pause();
    }, { threshold: 0.25 });
    observer.observe(element);
    return () => observer.disconnect();
  }, []);

  function toggle() {
    const element = video.current;
    if (!element) return;
    stopped.current = !element.paused;
    if (element.paused) void element.play().catch(() => {});
    else element.pause();
  }

  return (
    // The panel colour matches the table around the phone in the recording, and the faded sides hide the seam.
    <div className="grid items-center gap-14 rounded-[clamp(28px,4vw,56px)] bg-[#cfcfcf] px-[clamp(24px,6vw,96px)] py-[clamp(44px,7vw,100px)] md:grid-cols-2">
      <div className="flex flex-col items-start gap-[22px]">
        <h2 className="home-heading">Now watch it on a real table.</h2>
        <p className="max-w-[24em] text-xl leading-normal text-[#2c2c31]">One photo. A price on every figure. Then the whole collection on one chart.</p>
        <button type="button" onClick={toggle} className="home-press min-h-[50px] rounded-full bg-white px-6 text-[17px] font-bold">
          {playing ? "Pause video" : "Play video"}
        </button>
      </div>
      <video
        ref={video}
        src="/home/demo.mp4"
        poster="/home/demo-poster.jpg"
        muted
        loop
        playsInline
        preload="none"
        onPlay={() => setPlaying(true)}
        onPause={() => setPlaying(false)}
        aria-label="BrickValue pricing a group of minifigures, then showing a collection chart"
        className="aspect-[480/810] w-full max-w-[420px] justify-self-center mask-x-from-92% mask-x-to-100% object-cover"
      />
    </div>
  );
}
