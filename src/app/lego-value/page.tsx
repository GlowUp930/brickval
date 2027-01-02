import Link from "next/link";
import { Facts, GuidePage, Note, Steps } from "@/components/guide/GuidePage";
import { LotPrices } from "@/components/guide/LotPrices";
import { pageMetadata } from "@/lib/site";

export const metadata = pageMetadata("/lego-value");

export default function LegoValuePage() {
  return (
    <GuidePage
      campaign="lego-value"
      heading="Check what your LEGO is worth"
      intro="LEGO value comes from what buyers paid, not from a single asking price. Check sets and minifigures, then add up a lot."
      example={<LotPrices collection />}
      firstSection={(
        <Steps
          heading="How LEGO is valued"
          steps={[
            "Identify the exact item: a set number, or the right minifigure version.",
            "Look at completed BrickLink sales in the same condition, new or used.",
            "Use the average of those sales, and treat one high or low sale as a single data point.",
          ]}
        />
      )}
      questions={[
        { question: "What is my LEGO worth?", answer: "Add up what each set and minifigure recently sold for in the same condition as yours. That is an estimate, not a guaranteed sale price." },
        { question: "Should I use sold prices or asking prices?", answer: "Use completed sales first. Asking prices show what sellers hope to get. If an item has no recent sales, BrickValue shows the average asking price and labels it." },
        { question: "Does condition change LEGO value?", answer: "Yes. A sealed set, a complete used set, and a set with missing pieces or figures are different products to a buyer." },
        { question: "How do I check a whole lot?", answer: <>Identify each item, price it in the same condition, and add the figures. The iPhone app can <Link href="/lego-minifigure-scanner" className="underline underline-offset-4">scan up to 60 minifigures</Link> in one photo, then you can save them to a collection.</>, answerText: "Identify each item, price it in the same condition, and add the figures. The iPhone app can scan up to 60 minifigures in one photo, then you can save them to a collection." },
      ]}
    >
      <Facts
        heading="What changes the price"
        intro="Two copies of the same set or figure can sell for different amounts. These are the usual reasons."
        facts={[
          { name: "New or used", text: "A sealed set is priced as new. An opened set is priced as used, even if it was built once and stored carefully." },
          { name: "Completeness", text: "Missing minifigures, instructions, or key pieces lower the price. Extra parts do not automatically raise it." },
          { name: "The exact version", text: "Minifigures with a different print, cape, or legs are different catalog items, with their own sales." },
          { name: "Recent sales", text: "A price from years ago can be out of date. Recent completed sales are the better guide." },
        ]}
      />
      <Note heading="Where to check each kind of item">
        For a set, start with the <Link href="/lego-set-value" className="underline underline-offset-4">set number</Link>. For a loose figure, use the <Link href="/lego-minifigure-scanner" className="underline underline-offset-4">minifigure scanner</Link> or read how <Link href="/lego-minifigure-value" className="underline underline-offset-4">minifigure values</Link> are checked. To follow a whole list over time, use the <Link href="/lego-collection-tracker" className="underline underline-offset-4">collection tracker</Link>. You can also open the <Link href="/scan" className="underline underline-offset-4">web scanner</Link>.
      </Note>
      <Facts
        heading="A simple way to value a mixed lot"
        intro="Sort first, then price. A mixed box is easier to value once sets and figures are separated."
        facts={[
          { name: "Sets", text: "Find the number on the box or instructions. If both are gone, match the set in a catalog by theme and year, then check sold prices." },
          { name: "Minifigures", text: "Identify each figure, including accessories that belong to it. Then check used or new sold prices." },
          { name: "Loose bricks", text: "A pile of common parts is usually worth less than the sets and figures. Price the identifiable items first." },
          { name: "Selling later", text: <>If you plan to sell, read <Link href="/blog/how-to-price-lego-before-selling" className="underline underline-offset-4">how to price LEGO before selling</Link>.</> },
        ]}
      />
    </GuidePage>
  );
}
