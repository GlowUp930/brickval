import Image from "next/image";

export const APP_STORE_URL = "https://apps.apple.com/app/id6771715475";

export function AppStoreBadge() {
  return (
    <a href={APP_STORE_URL} aria-label="Download BrickValue on the App Store" className="block rounded-[14px]">
      <Image src="/home/app-store-badge.webp" alt="" width={654} height={219} unoptimized className="h-[60px] w-auto" />
    </a>
  );
}
