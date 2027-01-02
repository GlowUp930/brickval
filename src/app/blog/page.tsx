import Link from "next/link";
import { GuidePage } from "@/components/guide/GuidePage";
import { BLOG_POSTS, pageMetadata } from "@/lib/site";

export const metadata = pageMetadata("/blog");

export default function BlogIndexPage() {
  return (
    <GuidePage
      campaign="blog"
      heading="LEGO guides"
      intro="Short guides for scanning minifigures, checking value, and pricing a collection before you sell."
      example={(
        <ul className="flex flex-col gap-5">
          {BLOG_POSTS.map(post => (
            <li key={post.href} className="rounded-3xl border border-[var(--border)] bg-[var(--surface-2)] p-6">
              <Link href={post.href} className="text-xl font-extrabold underline underline-offset-4">{post.label}</Link>
              <p className="mt-3 leading-7 text-[var(--muted-strong)]">{post.summary}</p>
            </li>
          ))}
        </ul>
      )}
      firstSection={(
        <p className="max-w-prose text-lg leading-8 text-[var(--muted-strong)]">
          These guides describe what BrickValue does today. Minifigures can be identified from a photo. Sets are looked up by number. Prices come from completed BrickLink sales when those sales exist.
        </p>
      )}
      questions={[
        { question: "Where should I start?", answer: "If you have a loose minifigure, start with the blind bag guide or the minifigure scanner. If you have a set, start with the set number." },
        { question: "Are these prices official LEGO prices?", answer: "No. They are estimates from marketplace sales. LEGO retail prices are a different number." },
      ]}
    >
      <p className="max-w-prose text-lg leading-8">
        You can also check <Link href="/lego-value" className="underline underline-offset-4">LEGO value</Link>, the <Link href="/lego-set-value" className="underline underline-offset-4">set value</Link> page, or the <Link href="/lego-collection-tracker" className="underline underline-offset-4">collection tracker</Link>.
      </p>
    </GuidePage>
  );
}
