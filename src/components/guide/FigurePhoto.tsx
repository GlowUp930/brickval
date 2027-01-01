import Image from "next/image";

// The photo is a tray of three by two cells. All numbers are percentages of the whole photo.
const CELL = { width: 32.4, height: 47 };
const COLUMNS = [0, 33.8, 67.6];
const ROWS = [1.9, 50.5];

/** One figure, cut out of the homepage photo. `index` is its place in LOT_FIGURES. */
export function FigurePhoto({ index, alt, className }: { index: number; alt: string; className: string }) {
  return (
    <span style={{ aspectRatio: `${CELL.width} / ${CELL.height}` }} className={`relative block overflow-hidden ${className}`}>
      <Image
        src="/home/lot.webp"
        alt={alt}
        width={1014}
        height={1014}
        loading="eager"
        unoptimized
        className="absolute max-w-none"
        style={{
          width: `${1e4 / CELL.width}%`,
          left: `${-100 * COLUMNS[index % 3] / CELL.width}%`,
          top: `${-100 * ROWS[Math.floor(index / 3)] / CELL.height}%`,
        }}
      />
    </span>
  );
}
